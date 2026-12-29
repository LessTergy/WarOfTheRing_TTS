# /// script
# requires-python = ">=3.12,<3.13"
# dependencies = [
#   "pymongo==4.20.3", "pillow==13.0.0", "pywin32==312",
#   "winrt-Windows.Media.Ocr", "winrt-Windows.Globalization", "winrt-Windows.Graphics.Imaging",
#   "winrt-Windows.Storage.Streams", "winrt-Windows.Foundation", "winrt-Windows.Foundation.Collections",
# ]
# ///
"""Upload only changed B1 images through the foreground TTS Cloud Manager."""
import argparse
import hashlib
import http.client
import json
import shutil
import sys
import time
from pathlib import Path
from urllib.parse import urlsplit

import bson

import plan_atlases as planner
from cloud_manager import CloudManager

CARDS = "/WarOfTheRing_RU/Cards"
FACTIONS = CARDS + "/Warriors DLC"


def verify_url(url, path, expected):
    match = planner.STEAM_URL.fullmatch(url)
    if not match:
        raise ValueError("Unexpected Steam URL")
    address = urlsplit(url)
    connection = http.client.HTTPSConnection(address.hostname, timeout=30)
    try:
        connection.request("GET", address.path)
        response = connection.getresponse()
        if response.status != 200:
            raise RuntimeError(f"Steam HTTP {response.status}")
        size = path.stat().st_size
        data = response.read(size + 1)
        if (len(data) != size or hashlib.sha256(data).hexdigest() != expected
                or hashlib.sha1(data).hexdigest() != match[1].lower()):
            raise ValueError(f"Steam content mismatch: {path.name}")
    finally:
        connection.close()


def find_upload(remote, row, name, token):
    folders, files = planner.inventory(remote)
    if folders.count(row["folder"]) != 1:
        raise ValueError(f"Missing or ambiguous folder: {row['folder']}")
    hits = []
    for item in files.values():
        url = item.get("URL", "")
        match = planner.STEAM_URL.fullmatch(url)
        if match and match[1].lower() == token:
            if planner.cloud_path(item["Folder"]) != row["folder"]:
                raise ValueError(f"Identical content outside target folder: {name}")
            hits.append(url)
        elif item.get("Name", "").casefold() == name.casefold():
            raise ValueError(f"Cloud filename conflict: {name}")
    if len(hits) > 1:
        raise ValueError(f"Ambiguous uploaded URL: {name}")
    return hits[0] if hits else None


def wait_for_url(remote, row, name, token):
    deadline = time.monotonic() + 180
    while time.monotonic() < deadline:
        time.sleep(2)
        try:
            url = find_upload(remote, row, name, token)
        except (PermissionError, bson.errors.InvalidBSON):
            continue  # TTS may still be writing CloudInfo.bson
        if url:
            return url
    raise RuntimeError(f"Upload unconfirmed: {name}. Check Cloud Manager before retrying.")


def transfer(rows, remote, directory, execute, manager=None):
    if any(row["status"] == "unknown" for row in rows):
        raise ValueError("Unverified selection. Run npm run atlases:plan first")
    changes = [r for r in rows if r["status"] == "changed"]
    for row in changes:
        expected = FACTIONS if row["key"] in ("atlas.freeFactions", "atlas.shadowFactions") else CARDS
        if row["language"] != "ru" or row["folder"] != expected:
            raise ValueError(f"Unexpected RU folder for {row['key']}: {row['folder']}")
    if not changes:
        print("No changes")
        return

    journal = directory / "uploads.json"
    records = planner.read(journal) if journal.exists() else {}
    if not isinstance(records, dict):
        raise ValueError("Invalid upload journal")

    def save():
        temp = journal.with_suffix(".tmp")
        temp.write_text(json.dumps(records, ensure_ascii=False, indent=2), encoding="utf8")
        temp.replace(journal)

    for row in sorted(changes, key=lambda r: r["folder"]):
        path = Path(row["file"])
        sha = row["sha256"]
        name = f"RU_{path.stem}_{sha[:16]}.jpg"
        with path.open("rb") as stream:
            token = hashlib.file_digest(stream, "sha1").hexdigest()
        url = find_upload(remote, row, name, token)
        record = records.get(name)
        if record and (record["sha256"] != sha or record["folder"] != row["folder"]):
            raise ValueError(f"Conflicting journal entry: {name}")
        if not url and record:
            raise RuntimeError(f"Unresolved upload, automatic retry blocked: {name}")
        if not execute:
            print("Would reuse" if url else "Would upload", row["folder"], name)
            continue

        def remember(status, new_url=None):
            records[name] = dict(language="ru", key=row["key"], folder=row["folder"],
                                 sha256=sha, url=new_url, status=status)
            save()

        if not url:
            staged = directory / name
            shutil.copyfile(path, staged)
            if planner.file_hash(staged) != sha:
                raise ValueError(f"Build changed: {path}")
            if manager is None:
                manager = CloudManager()

            def before_send():
                if (planner.file_hash(staged) != sha or planner.file_hash(path) != sha
                        or find_upload(remote, row, name, token)):
                    raise ValueError("Selection changed before upload")
                remember("pending")

            manager.submit(row["folder"], staged, before_send)
            url = wait_for_url(remote, row, name, token)
        verify_url(url, path, sha)
        if planner.file_hash(path) != sha or find_upload(remote, row, name, token) != url:
            raise ValueError(f"Upload or build changed: {path}")
        remember("verified", url)
        print("Verified", row["folder"], name, url, flush=True)


def main():
    import msvcrt

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("atlases", nargs="*", default=["all"])
    parser.add_argument("--edition", choices=["standard", "with-promos"], default="standard")
    parser.add_argument("--folder")
    parser.add_argument("--remote", type=Path)
    parser.add_argument("--execute", action="store_true", help="Enable live Cloud Manager uploads")
    args = parser.parse_args()
    directory = planner.ROOT / "dist/atlas-publication"
    directory.mkdir(parents=True, exist_ok=True)
    with (directory / "upload.lock").open("a+b") as lock:
        msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        remote = args.remote or planner.steam_remote()
        rows = planner.plan(planner.ROOT, "ru", args.edition, args.atlases, args.folder, remote)
        transfer(rows, remote, directory, args.execute)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, bson.errors.InvalidBSON, http.client.HTTPException) as error:
        sys.exit(str(error))
