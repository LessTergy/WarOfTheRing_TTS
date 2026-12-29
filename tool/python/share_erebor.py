# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Publish only the standard RU Fate of Erebor JPG. Never edit the TTS catalog."""
import argparse
import hashlib
import http.client
import sys
from pathlib import Path

import bson

import check_steam_cloud as steam
import cloud_backup
import plan_atlases as planner
from steam_https import verify_url
from steam_publication import DIRECTORY, Publisher, save, send


def publish(client, remote, backup, execute):
    manifest, _ = cloud_backup.load_backup(backup)
    if cloud_backup.account_key(remote) != manifest["account"]:
        raise ValueError("Wrong account")
    row, = planner.plan(planner.ROOT, "ru", "standard", ["fateOfErebor"], None, remote)
    if row["status"] != "changed" or row["folder"] != "/WarOfTheRing_RU/Cards":
        raise ValueError(f"Expected a changed RU Cards atlas: {row['reason']}")
    path = Path(row["file"])
    data = path.read_bytes()
    sha = hashlib.sha256(data).hexdigest()
    if (sha != row["sha256"] or len(data) > 100 * 1024 * 1024
            or not data.startswith(b"\xff\xd8") or not data.endswith(b"\xff\xd9")):
        raise ValueError("JPG changed or invalid")
    token = hashlib.sha1(data).hexdigest().upper()
    name = f"RU_fateOfErebor_{sha[:16]}.jpg"
    storage = token + "_" + name
    encoded = storage.encode()
    journal = DIRECTORY / "erebor-steam.json"
    expected = dict(backup=backup.name, storage=storage, sha256=sha, size=len(data),
                    key=row["key"], folder=row["folder"], oldUrl=row["url"])
    if journal.exists():
        record = planner.read(journal)
        if (not isinstance(record, dict) or any(record.get(k) != v for k, v in expected.items())
                or record.get("status") not in ("shared", "verified")):
            raise RuntimeError("Conflicting or unresolved upload. Automatic retry blocked")
    else:
        legacy = DIRECTORY / "uploads.json"
        if legacy.exists() and name in planner.read(legacy):
            raise RuntimeError("Cloud Manager upload already recorded")
        sizes = client.inventory()
        hashes = {k: client.read_hash(k, sizes[k.encode()]) for k in cloud_backup.CATALOG}
        cloud_backup.check_current(manifest, remote, sizes, hashes)
        if (any(k.lower().startswith(token.lower().encode()) for k in sizes)
                or client.exists(client.handle, encoded) or (remote / storage).exists()):
            raise RuntimeError("Content or filename already present")
        pipe = client.get_pipe()
        if not pipe or client.show_quota() < len(data):
            raise RuntimeError("Missing Steam pipe or insufficient quota")
        if not execute:
            print("Ready to publish", storage, len(data), "bytes")
            return
        record = send(client, pipe, journal, expected, data)

    ugc = int(record["ugc"])
    if not 0 < ugc < 2**64 - 1:
        raise ValueError("Invalid UGC handle")
    url = f"https://steamusercontent-a.akamaihd.net/ugc/{ugc}/{token}/"
    print("Checking FileShare result", ugc, url, flush=True)
    verify_url(url, path, sha)
    if planner.file_hash(path) != sha:
        raise ValueError("Local JPG changed during verification")
    if client.read_hash(storage, len(data)) != sha:
        raise ValueError("Steam read-back mismatch")
    sizes = client.inventory()
    if cloud_backup.inventory(sizes) != manifest["files"] | {storage: len(data)}:
        raise ValueError("Unexpected inventory changes")
    for key, checksum in manifest["sha256"].items():
        if client.read_hash(key, sizes[key.encode()]) != checksum or planner.file_hash(remote / key) != checksum:
            raise ValueError("Cloud catalog changed")
    if record.get("status") != "verified" or record.get("url") != url:
        record.update(status="verified", url=url)
        save(journal, record)
    print("Verified HTTPS and Steam SHA-256:", sha)


def main():
    import msvcrt
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("backup", type=Path)
    parser.add_argument("--execute", action="store_true")
    parser.add_argument("--game-dir", type=Path)
    args = parser.parse_args()
    backup = args.backup.resolve()
    base, game = steam.installation(args.game_dir)
    DIRECTORY.mkdir(parents=True, exist_ok=True)
    with (DIRECTORY / "upload.lock").open("a+b") as lock:
        msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        client = Publisher(steam.load_client(game))
        with steam.session(client, base) as remote:
            publish(client, remote, backup, args.execute)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, bson.errors.BSONError, http.client.HTTPException) as error:
        sys.exit(str(error))
