# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Publish only the standard RU Fate of Erebor JPG. Never edit the TTS catalog."""
import argparse
import ctypes as c
import hashlib
import http.client
import json
import os
import sys
import time
from pathlib import Path

import bson

import check_steam_cloud as steam
import cloud_backup
import plan_atlases as planner
from steam_https import verify_url

DIRECTORY = planner.ROOT / "dist/atlas-publication"
CALL_COMPLETED = 703
FILE_SHARED = 1307


class Callback(c.Structure):
    _fields_ = [("user", c.c_int32), ("kind", c.c_int32), ("data", c.c_void_p), ("size", c.c_int32)]


class Completed(c.Structure):
    _fields_ = [("call", c.c_uint64), ("kind", c.c_int32), ("size", c.c_uint32)]


class Shared(c.Structure):
    _fields_ = [("result", c.c_int32), ("ugc", c.c_uint64), ("filename", c.c_char * 260)]


class Publisher(steam.Reader):
    def __init__(self, dll):
        super().__init__(dll)

        def bind(name, result, *args):
            return steam.bind_api(dll, name, result, *args)

        ptr, pipe = c.c_void_p, c.c_int32
        prefix = "ISteamRemoteStorage_"
        self.exists = bind(prefix + "FileExists", c.c_bool, ptr, c.c_char_p)
        self.write = bind(prefix + "FileWrite", c.c_bool, ptr, c.c_char_p, ptr, c.c_int32)
        self.share = bind(prefix + "FileShare", c.c_uint64, ptr, c.c_char_p)
        self.dispatch = bind("ManualDispatch_Init", None)
        self.get_pipe = bind("GetHSteamPipe", pipe)
        self.frame = bind("ManualDispatch_RunFrame", None, pipe)
        self.next_event = bind("ManualDispatch_GetNextCallback", c.c_bool, pipe, c.POINTER(Callback))
        self.release = bind("ManualDispatch_FreeLastCallback", None, pipe)
        self.result = bind("ManualDispatch_GetAPICallResult", c.c_bool, pipe, c.c_uint64,
                           ptr, c.c_int32, c.c_int32, c.POINTER(c.c_bool))

    def init(self):
        super().init()
        self.dispatch()

    def wait_share(self, pipe, call, filename):
        deadline = time.monotonic() + 180
        event = Callback()
        while time.monotonic() < deadline:
            self.frame(pipe)
            while self.next_event(pipe, c.byref(event)):
                try:
                    if event.kind != CALL_COMPLETED:
                        continue
                    if not event.data or event.size != c.sizeof(Completed):
                        raise RuntimeError("Unexpected Steam completion layout")
                    done = Completed.from_address(event.data)
                    if done.call != call:
                        continue
                    if done.kind != FILE_SHARED or done.size != c.sizeof(Shared):
                        raise RuntimeError(f"Unexpected FileShare callback {done.kind}/{done.size}")
                    shared, failed = Shared(), c.c_bool()
                    ok = self.result(pipe, call, c.byref(shared), done.size, FILE_SHARED, c.byref(failed))
                    if not ok or failed.value:
                        raise RuntimeError("Steam FileShare I/O failure")
                    if (shared.result != 1 or shared.ugc in (0, 2**64 - 1)
                            or shared.filename != filename):
                        raise RuntimeError(f"Invalid FileShare response (EResult {shared.result})")
                    return shared.ugc
                finally:
                    self.release(pipe)
            time.sleep(0.1)
        raise TimeoutError("FileShare result unknown. Automatic retry blocked")


def save(path, record):
    pending = path.with_suffix(".tmp")
    with pending.open("w", encoding="utf8") as stream:
        json.dump(record, stream, indent=2)
        stream.flush()
        os.fsync(stream.fileno())
    pending.replace(path)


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
        # Persist intent before the first side effect, even if the process dies inside Steam.
        record = dict(expected, status="pending")
        save(journal, record)
        if not client.write(client.handle, encoded, data, len(data)):
            raise RuntimeError("Steam FileWrite failed")
        call = client.share(client.handle, encoded)
        if not call:
            raise RuntimeError("Steam FileShare failed to start")
        record.update(status="sharing", call=str(call))
        save(journal, record)
        ugc = client.wait_share(pipe, call, encoded)
        record.update(status="shared", ugc=str(ugc))
        save(journal, record)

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
