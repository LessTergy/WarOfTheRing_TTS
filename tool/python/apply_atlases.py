# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Apply a verified Steam batch to RU and validate both editions in isolation."""
import argparse
import json
import shutil
import subprocess
import sys
from datetime import date
from pathlib import Path
from tempfile import TemporaryDirectory

import bson

import plan_atlases as planner
from cloud_backup import account_key
from publish_atlases import ROUTES, filename
from steam_publication import DIRECTORY

ROOT = planner.ROOT
SAVE = "WarOfTheRing.json"


def replacements(rows, receipts, remote, directory):
    folders, items = planner.inventory(remote)
    batch = {r["key"]: r for r in receipts}
    if len(batch) != len(receipts) or not batch.keys() <= ROUTES.keys() or {r["key"] for r in rows} != ROUTES.keys():
        raise ValueError("Unexpected atlas selection")
    changes = {}
    for row in rows:
        key, old = row["key"], row["url"]
        if row["status"] not in ("changed", "unchanged") or row["folder"] != ROUTES[key]:
            raise ValueError(f"Unverified source: {key}")
        if row["status"] == "unchanged":
            continue
        sha = row["sha256"]
        receipt = batch.get(key)
        if (not receipt or receipt["sha256"] != sha or receipt["status"] != "verified"
                or receipt["account"] != account_key(remote) or receipt["folder"] != row["folder"]
                or receipt["oldUrl"] != old):
            raise ValueError(f"Missing, stale or mismatched publication: {key}")
        # A previously published image can be selected again after switching editions.
        original = planner.read(directory / (sha + ".json"))
        if receipt != (original | {"oldUrl": old}):
            raise ValueError(f"Batch differs from the verified upload: {key}")
        url = receipt["url"]
        match = planner.STEAM_URL.fullmatch(url)
        storage = receipt["storage"]
        if (not match or storage != f"{match[1]}_{filename(key, sha)}"
                or storage not in items
                or f"/ugc/{receipt['ugc']}/" not in url or items[storage]["URL"] != url
                or items[storage]["Size"] != receipt["size"] or old == url):
            raise ValueError(f"Invalid publication URL or file: {key}")
        target = dict(url=url, folder=row["folder"])
        if planner.current_hash(remote, items, folders, target, [])[0] != sha:
            raise ValueError(f"Published JPG differs from build: {key}")
        name, = [name for name, item in items.items() if item["URL"] == old]
        source = items[name]
        changes[key] = dict(language="ru", key=key, oldUrl=old, newUrl=url, replacedAt=date.today().isoformat(),
                            cloudPath=row["folder"] + "/" + source["Name"], size=source["Size"],
                            sha256=planner.current_hash(remote, items, folders, dict(row), [])[0])
    return changes


def update_profile(data, changes):
    profile = json.loads(data)
    for key, value in profile:
        if key in changes:
            entry = changes[key]
            if value != entry["oldUrl"] or data.count(value.encode()) != 1:
                raise ValueError(f"Ambiguous or stale profile: {key}")
            data = data.replace(value.encode(), entry["newUrl"].encode())
    expected = [[k, changes[k]["newUrl"] if k in changes else v] for k, v in profile]
    urls = planner.select(expected, ["all"])
    if json.loads(data) != expected or len(set(urls.values())) != len(urls) or not changes.keys() <= urls.keys():
        raise ValueError("Unintended profile change")
    return data


def reconcile(previous, changes, saves):
    # UGC handles survive CDN aliases. A shared address must stay out of cleanup.
    def active(url):
        token = "/ugc/" + url.split("/ugc/")[1].split("/")[0] + "/" if "/ugc/" in url else url
        return any(token.encode() in data for data in saves)

    result = [r for r in previous if not active(r["oldUrl"])]
    for entry in changes.values():
        if not active(entry["oldUrl"]) and entry not in result:
            result.append(entry)
    return result


def compile_save(root, stage, lang):
    subprocess.run(["node", "node_modules/ts-node/dist/bin.js", "tool/main.ts", "compile",
                    str(root / "src" / SAVE), str(stage / SAVE), "--lang", lang],
                   cwd=ROOT, check=True)
    return stage / lang / SAVE


def compile_pair(root, stage):
    return {lang: compile_save(root, stage, lang).read_bytes() for lang in ("en", "ru")}


def verify_builds(before, after, bindings, profile, changes):
    if before["en"] != after["en"]:
        raise ValueError("EN build changed")
    expected = json.loads(before["ru"])
    targets = {(guid, field): (key, card[0] if card else None)
               for key, guid, field, *card in bindings if key in ROUTES}
    count = len(targets)
    seen = set()

    def visit(value):
        if isinstance(value, list):
            for child in value:
                visit(child)
        elif isinstance(value, dict):
            for field in ("ImageURL", "ImageSecondaryURL"):
                target = (value.get("GUID"), "CustomImage." + field)
                if target not in targets:
                    continue
                key, _ = targets.pop(target)
                if (value.get("Name") != "Custom_Tile" or not key.endswith("." + field)
                        or value["CustomImage"][field] != profile[key]):
                    raise ValueError(f"Wrong tile face: {target}")
                if key in changes:
                    value["CustomImage"][field] = changes[key]["newUrl"]
                seen.add(key)
            for deck, entry in value.get("CustomDeck", {}).items():
                target = (value.get("GUID"), f"CustomDeck.{deck}.FaceURL")
                if target not in targets:
                    continue
                key, card = targets.pop(target)
                if value.get("CardID") != card or entry["FaceURL"] != profile[key]:
                    raise ValueError(f"Wrong CardID or face: {target}")
                if key in changes:
                    entry["FaceURL"] = changes[key]["newUrl"]
                seen.add(key)
            for child in value.values():
                visit(child)

    visit(expected)
    if targets or seen != ROUTES.keys() or not changes.keys() <= seen or json.loads(after["ru"]) != expected:
        raise ValueError("Missing bindings or unexpected RU changes outside selected textures")
    print(f"Verified {count} texture bindings, EN byte-identical")


def install(original, updated):
    written = []
    try:
        for path, data in updated.items():
            if data == original[path]:
                continue
            with TemporaryDirectory(dir=path.parent) as tmp:
                pending = Path(tmp) / path.name
                pending.write_bytes(data)
                for file, old in original.items():
                    if file.read_bytes() != (updated[file] if file in written else old):
                        raise ValueError(f"Concurrent edit: {file}")
                pending.replace(path)
                written.append(path)
    except BaseException:
        for path in reversed(written):
            if path.read_bytes() == updated[path]:
                path.write_bytes(original[path])
        raise


def apply(edition, remote, execute):
    mod = ROOT / "mod"
    profile = mod / "locales/ru.json"
    registry = mod / "legacy-textures.json"
    directory = DIRECTORY / "steam" / account_key(remote)
    batch = directory / (edition + ".json")
    watched = [profile, registry, mod / "locales/en.json", mod / "locales/bindings.json",
               batch, remote / "CloudInfo.bson", remote / "CloudFolder.bson"]
    original = {p: p.read_bytes() for p in watched}
    rows = planner.plan(ROOT, "ru", edition, ["all"], None, remote)
    changes = replacements(rows, json.loads(original[batch]), remote, directory)
    new_profile = update_profile(original[profile], changes)
    with TemporaryDirectory() as temp:
        stage = Path(temp)
        copy = stage / "mod"
        shutil.copytree(mod, copy)
        before = compile_pair(copy, stage / "before")
        (copy / "locales/ru.json").write_bytes(new_profile)
        after = compile_pair(copy, stage / "after")
        verify_builds(before, after, planner.read(copy / "locales/bindings.json"),
                      dict(json.loads(original[profile])), changes)
    previous = json.loads(original[registry])
    legacy = reconcile(previous, changes, after.values())
    print(f"{edition}: {len(changes)} atlas changes, legacy {len(previous)} -> {len(legacy)}")
    if execute:
        if planner.plan(ROOT, "ru", edition, ["all"], None, remote) != rows:
            raise ValueError("Build or profile changed during verification")
        data = original[registry]
        if legacy != previous:
            data = (json.dumps(legacy, ensure_ascii=False, indent=2) + "\n").encode()
        install(original, {registry: data, profile: new_profile})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--edition", required=True, choices=["standard", "with-promos"])
    parser.add_argument("--execute", action="store_true")
    parser.add_argument("--remote", type=Path)
    args = parser.parse_args()
    try:
        apply(args.edition, args.remote or planner.steam_remote(), args.execute)
    except (OSError, ValueError, RuntimeError, KeyError, bson.errors.BSONError, subprocess.CalledProcessError) as error:
        sys.exit(str(error))
