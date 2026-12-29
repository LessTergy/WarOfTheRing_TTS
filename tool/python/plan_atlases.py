# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Read-only comparison of B1 atlas builds and the local TTS Cloud Manager inventory."""
import argparse
import hashlib
import json
import re
import sys
from pathlib import Path

import bson
from faction_tiles import TILE_KEYS

ROOT = Path(__file__).resolve().parents[2]
STEAM_URL = re.compile(r"https://(?:steamusercontent-a\.akamaihd\.net|steamusercontent\.com)"
                       r"/ugc/\d+/([0-9a-fA-F]{40})/?")


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def file_hash(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def cloud_path(value):
    if not isinstance(value, str):
        raise ValueError("Invalid Cloud Manager path")
    parts = value.replace("\\", "/").removeprefix("/").removesuffix("/").split("/")
    if any(p.strip() != p or p in ("", ".", "..") or ":" in p for p in parts):
        raise ValueError(f"Invalid Cloud Manager path: {value!r}")
    return "/" + "/".join(parts)


def steam_remote():
    if sys.platform != "win32":
        raise ValueError("Specify --remote for the TTS remote directory")
    import winreg
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam") as key:
        steam = Path(winreg.QueryValueEx(key, "SteamPath")[0])
    files = list((steam / "userdata").glob("*/286160/remote/CloudInfo.bson"))
    if len(files) != 1:
        raise ValueError("Missing or ambiguous Steam account. Specify --remote")
    return files[0].parent


def inventory(remote):
    folders = bson.decode((remote / "CloudFolder.bson").read_bytes())
    files = bson.decode((remote / "CloudInfo.bson").read_bytes())
    if not all(isinstance(item, dict) for item in files.values()):
        raise ValueError("Invalid CloudInfo.bson entries")
    return [cloud_path(f) for f in folders.values() if f], files


def select(profile, names):
    urls = {}
    for key, url in profile:
        if key.startswith("atlas.") or key in TILE_KEYS:
            if key in urls or (key not in TILE_KEYS and not re.fullmatch(r"atlas\.[A-Za-z0-9_]+", key)):
                raise ValueError(f"Invalid or duplicate key: {key}")
            urls[key] = url
    if names == ["all"]:
        keys = list(urls)
    elif names == ["factionCards"]:
        keys = sorted(TILE_KEYS)
    else:
        keys = [n if n in TILE_KEYS else "atlas." + n.removeprefix("atlas.") for n in names]
    if not keys or len(keys) != len(set(keys)) or not set(keys) <= urls.keys():
        raise ValueError("Select all or unique keys from: " + ", ".join(urls))
    return {k: urls[k] for k in keys}


def current_hash(remote, files, folders, row, history):
    url = row["url"]
    match = STEAM_URL.fullmatch(url) if isinstance(url, str) else None
    if not match:
        raise ValueError("Unsupported Steam URL")
    hits = [(name, item) for name, item in files.items() if item.get("URL") == url]
    if len(hits) != 1:
        raise ValueError("Active URL missing or ambiguous in Cloud Manager")
    name, item = hits[0]
    actual = cloud_path(item["Folder"])
    row["currentFolder"] = actual
    row["folder"] = row["folder"] or actual
    if folders.count(row["folder"]) != 1:
        raise ValueError("Target folder missing or ambiguous")
    if actual != row["folder"]:
        raise ValueError(f"Active URL belongs to {actual}, check destination")

    # Only a completed publication of the still-active URL is a baseline.
    for previous in reversed(history):
        if all(previous[k] == row[k] for k in ("language", "folder", "key", "url")):
            if not re.fullmatch("[0-9a-f]{64}", previous["sha256"]):
                raise ValueError("Invalid publication checksum")
            return previous["sha256"], "confirmed publication"

    # Steam's local file is usable only if the bytes match the active UGC identifier.
    if not re.fullmatch(r"[^/\\:]+\.jpe?g", name, re.I):
        raise ValueError("Invalid Steam filename")
    path = remote / name
    if path.resolve().parent != remote.resolve() or path.stat().st_size != item["Size"]:
        raise ValueError("Invalid Steam file location or size")
    token, checksum = hashlib.sha1(), hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            token.update(chunk)
            checksum.update(chunk)
    if token.hexdigest() != match[1].lower():
        raise ValueError("Local Steam file does not match URL")
    return checksum.hexdigest(), "verified local Steam copy"


def plan(root, language, edition, names, folder, remote):
    urls = select(read(root / "mod/locales" / f"{language}.json"), names)
    build = root / "dist/atlases" / language / edition
    journal = root / "dist/atlas-publication/confirmed.json"
    history = read(journal) if journal.is_file() else []
    if not isinstance(history, list) or not all(isinstance(entry, dict) for entry in history):
        raise ValueError("Invalid publication history")
    target = cloud_path(folder) if folder is not None else None
    problem = None
    try:
        remote = remote or steam_remote()
        folders, files = inventory(remote)
    except (OSError, ValueError, bson.errors.InvalidBSON) as error:
        problem = str(error)

    cache = read(build / ".cache/build.json")
    if not isinstance(cache, dict):
        raise ValueError("Invalid B1 build manifest")
    results = []
    for key, url in urls.items():
        jpg = build / (key.removeprefix("atlas.") + ".jpg")
        row = dict(language=language, edition=edition, key=key, url=url, folder=target, file=str(jpg))
        try:
            row["sha256"] = file_hash(jpg)
            entry = cache.get(jpg.name)
            if not isinstance(entry, dict) or row["sha256"] != entry.get("hash"):
                raise ValueError("JPG does not match the B1 build, rebuild it")
            if problem is not None:
                raise ValueError(problem)
            baseline, source = current_hash(remote, files, folders, row, history)
            row["publishedSha256"] = baseline
            same = baseline == row["sha256"]
            row["status"] = "unchanged" if same else "changed"
            row["reason"] = ("SHA-256 matches " if same else "SHA-256 differs from ") + source
        except (OSError, ValueError, KeyError, TypeError) as error:
            row.update(status="unknown", reason=str(error))
        results.append(row)
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("atlases", nargs="*", default=["all"])
    parser.add_argument("--dry-run", action="store_true", required=True)
    parser.add_argument("--lang", choices=["ru"], default="ru")
    parser.add_argument("--edition", choices=["standard", "with-promos"], default="standard")
    parser.add_argument("--folder", help="Full Cloud Manager folder. Default: keep each active folder")
    parser.add_argument("--remote", type=Path, help="Local Steam userdata/<account>/286160/remote")
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()
    try:
        rows = plan(ROOT, args.lang, args.edition, args.atlases, args.folder, args.remote)
    except (OSError, ValueError) as error:
        parser.error(str(error))
    if args.json:
        print(json.dumps(rows, indent=2, ensure_ascii=False))
    else:
        print(f"DRY RUN | {args.lang} | {args.edition}")
        for row in rows:
            print(row["status"], row["folder"] or "?", row["key"], row["file"], row["reason"], sep=" | ")
        for status in ("changed", "unchanged", "unknown"):
            print(status, sum(r["status"] == status for r in rows))
    return int(any(r["status"] == "unknown" for r in rows))


if __name__ == "__main__":
    sys.exit(main())
