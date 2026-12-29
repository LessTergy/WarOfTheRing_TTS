# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Publish changed RU face atlases, retaining their current TTS folders."""
import argparse
import hashlib
import http.client
import sys
import time
from contextlib import contextmanager
from datetime import datetime
from pathlib import Path

import bson

import check_cloud_format as catalog
import check_steam_cloud as steam
import cloud_backup as backup
import plan_atlases as planner
from steam_https import verify_url
from steam_publication import DIRECTORY, Publisher, save, send

CARDS = "/WarOfTheRing_RU/Cards"
WARRIORS = CARDS + "/Warriors DLC"
ROUTES = {f"atlas.{key}": CARDS for key in ("companions", "fateOfErebor", "freeCharacters",
                                           "freeStrategy", "shadowCharacters", "shadowStrategy")}
ROUTES.update({"atlas.freeFactions": WARRIORS, "atlas.shadowFactions": WARRIORS})
ROUTES.update(dict.fromkeys(sorted(planner.TILE_KEYS), WARRIORS + "/Factions"))
INFO = "CloudInfo.bson"


def filename(key, sha):
    return f"RU_{key.removeprefix('atlas.').replace('.', '_')}_{sha[:16]}.jpg"


def check_snapshot(client, remote, manifest):
    sizes = client.inventory()
    hashes = {k: client.read_hash(k, sizes[k.encode()]) for k in backup.CATALOG}
    backup.check_current(manifest, remote, sizes, hashes)


def select_changes(rows, client, remote, manifest, items, directory):
    jobs = []
    seen = set()
    for row in rows:
        key = row["key"]
        if (row["language"] != "ru" or key not in ROUTES or row["folder"] != ROUTES[key]
                or row["status"] not in ("changed", "unchanged")):
            raise ValueError(f"Unverified atlas or unexpected route: {key} {row['folder']}")
        active = [item for item in items.values() if item["URL"] == row["url"]]
        if len(active) != 1 or planner.cloud_path(active[0]["Folder"]) != row["folder"]:
            raise ValueError(f"Active registration changed: {key}")
        if row["status"] == "unchanged":
            continue
        path = Path(row["file"])
        data = path.read_bytes()
        sha = backup.digest(data)
        if (sha != row["sha256"] or len(data) > 100 * 1024 * 1024
                or not data.startswith(b"\xff\xd8") or not data.endswith(b"\xff\xd9")):
            raise ValueError(f"Invalid or changed build: {key}")
        token = hashlib.sha1(data).hexdigest().upper()
        name = filename(key, sha)
        storage = token + "_" + name
        journal = directory / (sha + ".json")
        expected = dict(account=manifest["account"], key=key, folder=row["folder"],
                        storage=storage, sha256=sha, size=len(data))
        existing = [k for k in manifest["files"] if k.upper().startswith(token)]
        if token in seen or any(k != storage for k in existing):
            raise ValueError(f"Ambiguous content: {key}")
        seen.add(token)
        if any(k != storage and item["Name"].casefold() == name.casefold() for k, item in items.items()):
            raise ValueError(f"Cloud filename conflict: {name}")
        if journal.exists():
            record = planner.read(journal)
            if (any(record.get(k) != v for k, v in expected.items())
                    or record.get("status") not in ("shared", "verified") or not existing):
                raise RuntimeError(f"Unresolved upload, automatic retry blocked: {key}")
        else:
            if existing or client.exists(client.handle, storage.encode()) or (remote / storage).exists():
                raise RuntimeError(f"Existing file without a verified receipt: {key}")
            record = dict(expected, status="new", oldUrl=row["url"])
        if storage in items:
            item = items[storage]
            if (item["URL"] != record.get("url") or planner.cloud_path(item["Folder"]) != row["folder"]
                    or item["Size"] != len(data) or item["Name"] != name):
                raise ValueError(f"Unexpected registration: {key}")
        jobs.append((path, journal, record))
        action = "reuse" if storage in items else "resume" if existing else "upload"
        print(action, key, row["folder"], len(data), flush=True)
    return jobs


def verify_shared(client, path, record):
    ugc = int(record["ugc"])
    if not 0 < ugc < 2**64 - 1:
        raise ValueError("Invalid FileShare handle")
    token = record["storage"].split("_", 1)[0]
    url = f"https://steamusercontent-a.akamaihd.net/ugc/{ugc}/{token}/"
    if record.get("url", url) != url:
        raise ValueError("Receipt URL mismatch")
    if client.read_hash(record["storage"], record["size"]) != record["sha256"]:
        raise ValueError("Steam read-back mismatch")
    if record["status"] != "verified":
        # CDN propagation may lag FileShare. Only retry GET, never a Steam write.
        for attempt in range(3):
            try:
                verify_url(url, path, record["sha256"])
                break
            except (OSError, RuntimeError, http.client.HTTPException):
                if attempt == 2:
                    raise
                time.sleep(3)
    if planner.file_hash(path) != record["sha256"]:
        raise ValueError("Build changed while uploading")
    return dict(record, url=url, status="verified")


def register(client, remote, manifest, raw, additions, directory, snapshot):
    before = raw[INFO]
    items = catalog.decode_exact(before, INFO)
    urls = {item["URL"] for item in items.values()}
    for storage, item in additions.items():
        if storage in items or item["URL"] in urls:
            raise ValueError("Duplicate registration")
        urls.add(item["URL"])
        catalog.check_asset(remote, storage, item, {planner.cloud_path(item["Folder"]).casefold()})
    candidate = bson.encode(items | additions)
    if (candidate[4:len(before) - 1] != before[4:-1]
            or catalog.decode_exact(candidate, INFO) != items | additions):
        raise ValueError("Catalog would alter existing entries")
    after = manifest | {"files": manifest["files"] | {INFO: len(candidate)},
                        "sha256": manifest["sha256"] | {INFO: backup.digest(candidate)}}
    journal = directory / "catalog.json"
    state = dict(backup=snapshot.name, after=after["sha256"][INFO], added=list(additions))
    check_snapshot(client, remote, manifest)
    save(journal, dict(state, status="pending"))
    check_snapshot(client, remote, manifest)
    if not client.write(client.handle, INFO.encode(), candidate, len(candidate)):
        raise RuntimeError("CloudInfo write unconfirmed. Automatic retry blocked")
    for attempt in range(16):
        try:
            check_snapshot(client, remote, after)
            break
        except (OSError, RuntimeError, ValueError):
            if attempt == 15:
                raise
            time.sleep(1)
    catalog.audit(remote)
    save(journal, dict(state, status="verified"))


def publish(client, remote, rows, edition, execute):
    sizes = client.inventory()
    hashes = {k: client.read_hash(k, sizes[k.encode()]) for k in backup.CATALOG}
    manifest = dict(account=backup.account_key(remote), files=backup.inventory(sizes), sha256=hashes)
    backup.check_current(manifest, remote, sizes, hashes)
    raw = backup.read_catalog(remote, hashes)
    folder_list, items = planner.inventory(remote)
    if any(folder_list.count(row["folder"]) != 1 for row in rows):
        raise ValueError("Unknown or ambiguous Cloud folder")
    directory = DIRECTORY / "steam" / manifest["account"]
    catalog_log = directory / "catalog.json"
    if catalog_log.exists():
        state = planner.read(catalog_log)
        if state["status"] == "pending":
            if hashes[INFO] != state["after"]:
                raise RuntimeError("Unresolved CloudInfo write. Automatic retry blocked")
            if execute:
                save(catalog_log, dict(state, status="verified"))
    jobs = select_changes(rows, client, remote, manifest, items, directory)
    if not jobs:
        print("No changes")
        return
    needed = sum(r["size"] for _, _, r in jobs if r["status"] == "new")
    pipe = client.get_pipe()
    if not pipe or client.show_quota() < needed:
        raise RuntimeError("Missing Steam pipe or insufficient quota")
    if not execute:
        print("Preview only. New bytes:", needed)
        return
    directory.mkdir(parents=True, exist_ok=True)
    snapshot = None
    if any(r["storage"] not in items for _, _, r in jobs):
        snapshot = backup.create(remote, sizes, hashes)
        print("Backup:", snapshot.name, flush=True)
    additions, verified = {}, []
    active_urls = {row["key"]: row["url"] for row in rows}
    for path, journal, record in jobs:
        storage = record["storage"]
        if record["status"] == "new":
            data = path.read_bytes()
            check_snapshot(client, remote, manifest)
            if backup.digest(data) != record["sha256"] or client.exists(client.handle, storage.encode()):
                raise ValueError("Build or destination changed")
            print("Sending", record["key"], flush=True)
            record = send(client, pipe, journal, record, data)
            manifest["files"][storage] = len(data)
        result = verify_shared(client, path, record)
        if result != record:
            save(journal, result)
        # The receipt retains its original history. The batch binds to today's profile.
        verified.append(result | {"oldUrl": active_urls[result["key"]]})
        print("Verified", result["key"], result["url"], flush=True)
        if storage not in items:
            additions[storage] = dict(URL=result["url"], Folder=result["folder"].strip("/").replace("/", "\\"),
                                      Name=storage.split("_", 1)[1], Size=result["size"],
                                      Date=datetime.now().strftime("%m/%d/%Y %H:%M:%S"))
    check_snapshot(client, remote, manifest)
    if additions:
        register(client, remote, manifest, raw, additions, directory, snapshot)
    output = directory / (edition + ".json")
    if not output.exists() or planner.read(output) != verified:
        save(output, verified)
    print(f"Uploaded {needed} bytes, registered {len(additions)}, verified {len(verified)}")


@contextmanager
def publication_lock():
    import msvcrt
    DIRECTORY.mkdir(parents=True, exist_ok=True)
    with (DIRECTORY / "upload.lock").open("a+b") as lock:
        msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        yield


def run_batch(edition, execute, game_dir=None, preview=None):
    base, game = steam.installation(game_dir)
    client = Publisher(steam.load_client(game))
    with steam.session(client, base) as remote:
        rows = planner.plan(planner.ROOT, "ru", edition, ["all"], None, remote)
        if {r["key"] for r in rows} != ROUTES.keys():
            raise ValueError("Incomplete RU publication set")
        if preview is not None and preview != (remote, rows):
            raise ValueError("Steam account or publication plan changed. Preview again.")
        publish(client, remote, rows, edition, execute)
        return remote, rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--edition", required=True, choices=["standard", "with-promos"])
    parser.add_argument("--game-dir", type=Path)
    parser.add_argument("--execute", action="store_true")
    args = parser.parse_args()
    with publication_lock():
        run_batch(args.edition, args.execute, args.game_dir)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, KeyError, bson.errors.BSONError, http.client.HTTPException) as error:
        sys.exit(str(error))
