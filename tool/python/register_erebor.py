# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Register the verified Erebor upload without modifying folders or the mod."""
import argparse
import ctypes as c
import hashlib
import re
import sys
import time
from datetime import datetime
from pathlib import Path

import bson

import check_cloud_format as catalog
import check_steam_cloud as steam
import cloud_backup as backup
import plan_atlases as planner
from steam_publication import DIRECTORY, save

INFO = "CloudInfo.bson"
TREE = "CloudFolder.bson"
FOLDER = r"WarOfTheRing_RU\Cards"
KEY = "atlas.fateOfErebor"


def prepare(remote, snapshot, receipt, date):
    if (receipt.get("status") != "verified" or receipt.get("key") != KEY
            or receipt.get("folder") != planner.cloud_path(FOLDER)
            or not re.fullmatch("[a-f0-9]{64}", receipt["backup"])):
        raise ValueError("Expected verified RU Erebor upload")
    before, original = backup.load_backup(backup.BACKUPS / receipt["backup"])
    manifest, raw = backup.load_backup(snapshot)
    if (before["account"] != manifest["account"] or manifest["account"] != backup.account_key(remote)
            or original != raw or receipt["storage"] in before["files"]
            or manifest["files"] != before["files"] | {receipt["storage"]: receipt["size"]}):
        raise ValueError("Expected only the verified JPG since publication began")

    jpg = planner.ROOT / "dist/atlases/ru/standard/fateOfErebor.jpg"
    data = jpg.read_bytes()
    token = hashlib.sha1(data).hexdigest().upper()
    sha = backup.digest(data)
    name = f"RU_fateOfErebor_{sha[:16]}.jpg"
    storage = token + "_" + name
    ugc = int(receipt["ugc"])
    url = f"https://steamusercontent-a.akamaihd.net/ugc/{ugc}/{token}/"
    active = planner.select(planner.read(planner.ROOT / "mod/locales/ru.json"), [KEY])[KEY]
    if (not 0 < ugc < 2**64 - 1 or receipt["storage"] != storage or receipt["url"] != url
            or receipt["sha256"] != sha or receipt["size"] != len(data) or receipt["oldUrl"] != active):
        raise ValueError("Upload receipt does not match the atlas or active URL")

    folders = bson.decode(raw[TREE])
    items = bson.decode(raw[INFO])
    if list(folders.values()).count(FOLDER) != 1 or sum(
            item["URL"] == active and item["Folder"] == FOLDER for item in items.values()) != 1:
        raise ValueError("Missing or ambiguous Cards folder or old atlas")
    for key, item in items.items():
        if (key.upper().startswith(token) or item["Name"].casefold() == name.casefold()
                or f"/ugc/{ugc}/" in item["URL"]):
            raise ValueError("Conflicting catalog entry")
    entry = dict(URL=url, Folder=FOLDER, Name=name, Size=len(data), Date=date)
    catalog.check_asset(remote, storage, entry, {planner.cloud_path(FOLDER).casefold()})
    candidate = bson.encode(items | {storage: entry})
    # BSON length and the final terminator change. Every old element must stay byte-exact.
    if (candidate[4:len(raw[INFO]) - 1] != raw[INFO][4:-1]
            or catalog.decode_exact(candidate, INFO) != items | {storage: entry}):
        raise ValueError("Catalog would change existing entries")
    return manifest, candidate


def verify(client, remote, manifest, receipt):
    sizes = client.inventory()
    if backup.inventory(sizes) != manifest["files"]:
        raise ValueError("Steam inventory changed")
    if client.read_hash(receipt["storage"], receipt["size"]) != receipt["sha256"]:
        raise ValueError("Steam JPG differs from verified upload")
    hashes = {k: client.read_hash(k, sizes[k.encode()]) for k in (TREE, INFO)}
    backup.check_current(manifest, remote, sizes, hashes)


def register(client, remote, snapshot, execute):
    receipt = planner.read(DIRECTORY / "erebor-steam.json")
    journal = DIRECTORY / "erebor-catalog.json"
    previous = planner.read(journal) if journal.exists() else None
    date = previous["date"] if previous is not None else datetime.now().strftime("%m/%d/%Y %H:%M:%S")
    manifest, candidate = prepare(remote, snapshot, receipt, date)
    record = dict(backup=snapshot.name, date=date, storage=receipt["storage"],
                  before=manifest["sha256"][INFO], after=backup.digest(candidate))
    expected = manifest | {"files": manifest["files"] | {INFO: len(candidate)},
                           "sha256": manifest["sha256"] | {INFO: record["after"]}}
    if previous is not None:
        if any(previous.get(k) != v for k, v in record.items()):
            raise ValueError("Conflicting catalog journal")
        # A previous attempt can only be verified, never replayed automatically.
        verify(client, remote, expected, receipt)
    else:
        verify(client, remote, manifest, receipt)
        if not execute:
            print("Ready to add", receipt["storage"], "to", FOLDER)
            return
        save(journal, dict(record, status="pending"))
        verify(client, remote, manifest, receipt)
        if not client.write_info(candidate):
            raise RuntimeError("CloudInfo FileWrite failed. Automatic retry blocked")
        for attempt in range(16):
            try:
                verify(client, remote, expected, receipt)
                break
            except (OSError, RuntimeError, ValueError):
                if attempt == 15:
                    raise
                time.sleep(1)
    catalog.audit(remote)
    if previous != dict(record, status="verified"):
        save(journal, dict(record, status="verified"))
    print("Verified single entry:", receipt["storage"], FOLDER)


class Registrar(steam.Reader):
    def __init__(self, dll):
        super().__init__(dll)
        self.write = steam.bind_api(dll, "ISteamRemoteStorage_FileWrite", c.c_bool,
                                    c.c_void_p, c.c_char_p, c.c_void_p, c.c_int32)

    def write_info(self, data):
        return self.write(self.handle, INFO.encode(), data, len(data))


def main():
    import msvcrt
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("snapshot", type=Path, help="Backup taken after the FileShare trial")
    parser.add_argument("--execute", action="store_true")
    parser.add_argument("--game-dir", type=Path)
    args = parser.parse_args()
    snapshot = args.snapshot.resolve()
    base, game = steam.installation(args.game_dir)
    with (DIRECTORY / "upload.lock").open("a+b") as lock:
        msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        client = Registrar(steam.load_client(game))
        with steam.session(client, base) as remote:
            register(client, remote, snapshot, args.execute)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, KeyError, bson.errors.BSONError) as error:
        sys.exit(str(error))
