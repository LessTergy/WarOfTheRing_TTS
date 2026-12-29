# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Find unused TTS Steam URLs in current EN/RU builds. Never remove cloud files."""
import argparse
import hashlib
import json
import re
import subprocess
import sys
from datetime import date
from pathlib import Path
from tempfile import TemporaryDirectory

import bson

import check_cloud_format
import check_steam_cloud
from cloud_backup import account_key
from plan_atlases import ROOT, STEAM_URL, cloud_path, file_hash, inventory


def git_objects():
    # Read each reachable object once, without checking out historical branches.
    ids = subprocess.check_output(["git", "rev-list", "--objects", "--all", "--no-object-names"],
                                  cwd=ROOT).splitlines(keepends=True)
    for start in range(0, len(ids), 256):
        yield subprocess.check_output(["git", "cat-file", "--batch"], cwd=ROOT,
                                      input=b"".join(ids[start:start + 256]))


def history_evidence(extras, objects, workshop):
    # The same bytes can be shared by different accounts or under multiple names.
    # Record matching handles as evidence only, never as the file's own URL.
    matches = {row["sha1"]: set() for row in extras}
    pattern = re.compile(rb"/ugc/([0-9]+)/([0-9a-f]{40})(?![0-9a-f])", re.I)

    def handles(data):
        for handle, digest in pattern.findall(data.replace(b"\\/", b"/")):
            key = digest.decode().lower()
            if key in matches:
                yield key, handle.decode()

    for data in objects:
        for key, handle in handles(data):
            matches[key].add(handle)
    published = set(handles(workshop))
    for row in extras:
        key = row["sha1"]
        row["gitHandles"] = sorted(matches[key])
        row["workshopUploadHandles"] = sorted(h for k, h in published if k == key)
        row["sameBytesAs"] = [other["file"] for other in extras
                              if other is not row and other["sha256"] == row["sha256"]]


def references():
    # Include script/XML literals and inactive profile bindings, but never the legacy list.
    inputs = [p for d in ("mod/src", "mod/locales") for p in (ROOT / d).rglob("*") if p.is_file()]
    texts = {"source": "\n".join(p.read_text(encoding="utf-8-sig") for p in inputs)}
    with TemporaryDirectory() as temp:
        target = Path(temp) / "WarOfTheRing.json"
        for lang in ("en", "ru"):
            subprocess.run(["node", "node_modules/ts-node/dist/bin.js", "tool/main.ts", "compile",
                            "mod/src/WarOfTheRing.json", str(target), "--lang", lang], cwd=ROOT, check=True)
            text = (target.parent / lang / target.name).read_text(encoding="utf-8-sig")
            if not json.loads(text).get("ObjectStates") or "/ugc/" not in text:
                raise ValueError(f"Incomplete {lang} build")
            texts[lang] = text
    return {key: text.lower().replace("\\/", "/") for key, text in texts.items()}


def classify(items, texts):
    rows = []
    for name, item in sorted(items.items()):
        url = item["URL"]
        handle, digest = url.lower().rstrip("/").split("/")[-2:]
        # A CDN alias or a different content revision of the same handle is still protected.
        used = [key for key, text in texts.items() if handle in text]
        same = [key for key, text in texts.items() if digest in text]
        folder = cloud_path(item["Folder"]) if item["Folder"] else ""
        rows.append(dict(file=name, oldUrl=url, cloudPath=folder + "/" + item["Name"],
                         size=item["Size"], usedBy=used, sameContentIn=same))
    return rows


def scan(remote, texts, sizes, metadata, history=False):
    def verify():
        files = {p.name.encode(): p.stat().st_size for p in remote.iterdir() if p.is_file()}
        if files != sizes or any(file_hash(remote / k) != v for k, v in metadata.items()):
            raise ValueError("Steam inventory and local snapshot differ")

    verify()
    check_cloud_format.audit(remote)
    _, items = inventory(remote)
    rows = classify(items, texts)
    for row in rows:
        if not row["usedBy"]:
            row["sha256"] = file_hash(remote / row["file"])
    extras = []
    for key in sorted(sizes):
        name = key.decode()
        if name in items or name in metadata:
            continue
        path = remote / name
        if path.is_symlink() or path.resolve().parent != remote.resolve():
            raise ValueError("Unexpected Steam path")
        with path.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha1").hexdigest()
        extras.append(dict(file=name, sha1=digest, sha256=file_hash(path), size=sizes[key],
                           sameContentIn=[key for key, text in texts.items() if digest in text]))
    if history:
        workshop = b""
        if b"WorkshopUpload" in sizes:
            workshop = (remote / "WorkshopUpload").read_bytes()
            save = bson.decode(workshop)
            if not isinstance(save.get("ObjectStates"), list):
                raise ValueError("Unrecognized WorkshopUpload")
        history_evidence(extras, git_objects(), workshop)
        print(f"Unindexed content matches: {sum(bool(r['gitHandles']) for r in extras)} in Git, "
              f"{sum(bool(r['workshopUploadHandles']) for r in extras)} in WorkshopUpload")
    verify()
    return dict(indexed=rows, withoutUrl=extras, metadata=list(metadata))


def protect_pending(rows, receipt, current):
    if receipt.get("status") != "verified" or receipt.get("oldUrl") != current:
        return
    for row in rows:
        if (not row["usedBy"] and row["file"] == receipt["storage"]
                and row["oldUrl"] == receipt["url"] and row["sha256"] == receipt["sha256"]):
            row["pendingPublication"] = True


def protect_publications(rows, directory, account, profile, legacy):
    # A superseded trial is eligible for review even while its replacement awaits B2.3.
    replaced = {entry["oldUrl"] for entry in legacy if entry.get("newUrl")}
    paths = [directory / "erebor-steam.json"]
    paths.extend(p for p in (directory / "steam" / account).glob("*.json")
                 if re.fullmatch("[0-9a-f]{64}", p.stem))
    for path in paths:
        if not path.is_file():
            continue
        receipt = json.loads(path.read_bytes())
        if receipt.get("url") not in replaced:
            protect_pending(rows, receipt, profile.get(receipt["key"]))


def candidate(row):
    return not row["usedBy"] and not row.get("pendingPublication")


def merge(previous, rows):
    if not isinstance(previous, list) or not all(isinstance(r, dict) and isinstance(r.get("oldUrl"), str)
                                                 for r in previous):
        raise ValueError("Invalid legacy register")
    def identity(row):
        url = row["oldUrl"]
        return url.rstrip("/").split("/")[-2] if STEAM_URL.fullmatch(url) else url

    active = {identity(r) for r in rows if not candidate(r)}
    result = [r for r in previous if identity(r) not in active]
    known = {identity(r) for r in result}
    for row in rows:
        if candidate(row) and identity(row) not in known:
            result.append(dict(reason="missingFromCurrentMod", detectedAt=date.today().isoformat(),
                               oldUrl=row["oldUrl"], cloudPath=row["cloudPath"], sha256=row["sha256"],
                               size=row["size"], sameContentIn=row["sameContentIn"]))
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group()
    source.add_argument("--game-dir", type=Path)
    source.add_argument("--remote", type=Path, help="Local snapshot for offline preview only")
    parser.add_argument("--update-legacy", action="store_true")
    parser.add_argument("--history", action="store_true", help="Compare unindexed files with Git and WorkshopUpload")
    args = parser.parse_args()
    if args.remote and args.update_legacy:
        parser.error("Use a verified Steam inventory to update legacy")
    registry = ROOT / "mod/legacy-textures.json"
    previous = json.loads(registry.read_bytes())
    texts = references()
    if args.remote:
        remote = args.remote
        sizes = {p.name.encode(): p.stat().st_size for p in remote.iterdir() if p.is_file()}
        metadata = {k: file_hash(remote / k) for k in ("CloudInfo.bson", "CloudFolder.bson")}
    else:
        remote, sizes, metadata = check_steam_cloud.snapshot(args.game_dir)
    report = scan(remote, texts, sizes, metadata, args.history)
    profile = dict(json.loads((ROOT / "mod/locales/ru.json").read_text(encoding="utf-8-sig")))
    protect_publications(report["indexed"], ROOT / "dist/atlas-publication", account_key(remote), profile, previous)
    path = ROOT / "dist/cloud-usage.json"
    path.parent.mkdir(exist_ok=True)
    path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf8")
    unused = [r for r in report["indexed"] if candidate(r)]
    print(f"{len(sizes)} files, {len(unused)} unused URLs ({sum(r['size'] for r in unused)} bytes), "
          f"{len(report['withoutUrl'])} unindexed. See dist/cloud-usage.json")
    if args.update_legacy:
        updated = merge(previous, report["indexed"])
        if updated != previous:
            with TemporaryDirectory(dir=registry.parent) as temp:
                pending = Path(temp) / registry.name
                pending.write_text(json.dumps(updated, indent=2, ensure_ascii=False) + "\n",
                                   encoding="utf8", newline="\n")
                if json.loads(registry.read_bytes()) != previous:
                    raise ValueError("Legacy register changed during scan")
                pending.replace(registry)
        print(f"Legacy entries: {len(previous)} -> {len(updated)}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, bson.errors.BSONError, subprocess.CalledProcessError) as error:
        sys.exit(str(error))
