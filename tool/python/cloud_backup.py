# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Snapshot Steam metadata. Restore only into a new isolated directory."""
import argparse
import hashlib
import json
import sys
from datetime import datetime, timezone
from pathlib import Path
from tempfile import TemporaryDirectory
from uuid import uuid4

import bson

import check_cloud_format
import check_steam_cloud as steam
from plan_atlases import ROOT

CATALOG = ("CloudInfo.bson", "CloudFolder.bson")
BACKUPS = ROOT / "dist/cloud-backups"
RESTORES = ROOT / "dist/cloud-restores"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def read_catalog(directory, hashes):
    raw = {}
    for name in CATALOG:
        data = (directory / name).read_bytes()
        if digest(data) != hashes[name]:
            raise ValueError(f"{name}: SHA-256 mismatch or concurrent edit")
        check_cloud_format.decode_exact(data, name)
        raw[name] = data
    return raw


def inventory(sizes):
    return {name.decode("utf8"): size for name, size in sorted(sizes.items())}


def account_key(remote):
    # Bind the backup to the Steam account without storing a local path.
    return digest(remote.parent.parent.name.encode())


def check_current(manifest, remote, sizes, hashes):
    if account_key(remote) != manifest["account"]:
        raise ValueError("Different Steam account")
    if hashes != manifest["sha256"] or inventory(sizes) != manifest["files"]:
        raise ValueError("Steam metadata or inventory changed since backup")
    local = {p.name: p.stat().st_size for p in remote.iterdir() if p.is_file()}
    if local != manifest["files"]:
        raise ValueError("Local inventory differs from Steam")
    read_catalog(remote, hashes)


def load_backup(directory):
    data = (directory / "manifest.json").read_bytes()
    if directory.name != digest(data):
        raise ValueError("Backup manifest checksum mismatch")
    manifest = json.loads(data)
    if (not isinstance(manifest, dict) or manifest.get("version") != 1
            or manifest.get("appId") != steam.APP_ID or not isinstance(manifest.get("files"), dict)
            or not isinstance(manifest.get("sha256"), dict) or set(manifest["sha256"]) != set(CATALOG)
            or not isinstance(manifest.get("account"), str)):
        raise ValueError("Unsupported backup manifest")
    raw = read_catalog(directory, manifest["sha256"])
    sizes = {name: len(data) for name, data in raw.items()}
    sizes.update({name: item["Size"] for name, item in bson.decode(raw["CloudInfo.bson"]).items()})
    if any(manifest["files"].get(name) != size for name, size in sizes.items()):
        raise ValueError("Backup inventory inconsistent with catalog")
    return manifest, raw


def create(remote, sizes, hashes):
    raw = read_catalog(remote, hashes)
    check_cloud_format.audit(remote)
    manifest = dict(version=1, appId=steam.APP_ID, account=account_key(remote),
                    createdAt=datetime.now(timezone.utc).isoformat(),
                    files=inventory(sizes), sha256=hashes)
    data = json.dumps(manifest, ensure_ascii=False, indent=2).encode("utf8")
    BACKUPS.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=BACKUPS) as temp:
        staging = Path(temp) / digest(data)
        staging.mkdir()
        (staging / "manifest.json").write_bytes(data)
        for name, content in raw.items():
            (staging / name).write_bytes(content)
        load_backup(staging)
        check_current(manifest, remote, sizes, hashes)
        return staging.rename(BACKUPS / staging.name)


def restore(directory):
    manifest, raw = load_backup(directory)
    RESTORES.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=RESTORES) as temp:
        staging = Path(temp) / "catalog"
        staging.mkdir()
        for name, content in raw.items():
            (staging / name).write_bytes(content)
        read_catalog(staging, manifest["sha256"])
        return staging.rename(RESTORES / ("restored-" + uuid4().hex))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    for action in ("create", "compare", "restore"):
        command = commands.add_parser(action)
        if action != "create":
            command.add_argument("backup", type=Path)
        if action != "restore":
            command.add_argument("--game-dir", type=Path)
    args = parser.parse_args()
    if args.action == "restore":
        print("Verified isolated restore:", restore(args.backup))
    elif args.action == "compare":
        manifest, _ = load_backup(args.backup)
        check_current(manifest, *steam.snapshot(args.game_dir))
        print("Account, inventory and metadata match the backup")
    else:
        print("Verified backup:", create(*steam.snapshot(args.game_dir)))


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, bson.errors.BSONError) as error:
        sys.exit(str(error))
