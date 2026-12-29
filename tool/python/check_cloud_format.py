# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Audit the local TTS 2.0 catalog without connecting to Steam or writing files."""
import argparse
import hashlib
import re
import sys
from pathlib import Path

import bson

from plan_atlases import STEAM_URL, cloud_path, steam_remote


def decode_exact(raw, name):
    # Keep the complete document, including unknown fields and BSON numeric types.
    document = bson.decode(raw)
    if not document or bson.encode(document) != raw:
        raise ValueError(f"{name}: empty or lossy BSON round trip")
    return document


def check_source(data, item):
    if "SourceSize" not in item and "SourceHash" not in item:
        return "absent"
    size, digest = item.get("SourceSize"), item.get("SourceHash")
    if (type(size) is not int or size <= 0 or not isinstance(digest, str)
            or not re.fullmatch("[0-9A-Fa-f]{40}", digest)):
        raise ValueError("Invalid SourceSize/SourceHash pair")
    if size == len(data) and hashlib.sha1(data).hexdigest() == digest.lower():
        return "identical"

    # Observed on one PNG. Only accept the candidate if BOTH source fields match.
    if data.startswith(b"\x89PNG\r\n\x1a\n") and size < len(data):
        start = 8
        while start + 12 <= len(data):
            end = start + 12 + int.from_bytes(data[start:start + 4], "big")
            if end > len(data):
                break
            if data[start + 4:start + 8] == b"iTXt" and end - start == len(data) - size:
                candidate = hashlib.sha1(memoryview(data)[:start])
                candidate.update(memoryview(data)[end:])
                if candidate.hexdigest() == digest.lower():
                    return "PNG without one iTXt"
            start = end
    raise ValueError("Unverified source bytes or unsupported transformation")


def check_asset(remote, name, item, folders):
    if not isinstance(item, dict) or not all(isinstance(item.get(k), str)
                                             for k in ("Name", "URL", "Folder", "Date")):
        raise ValueError("Invalid CloudInfo record")
    match = STEAM_URL.fullmatch(item["URL"])
    if (not match or not item["Date"] or not item["Name"] or type(item.get("Size")) is not int
            or item["Size"] <= 0 or name != match[1] + "_" + item["Name"]
            or any(c in name for c in "/\\:")):
        raise ValueError("Invalid UGC filename, URL, date or size")
    if item["Folder"] and cloud_path(item["Folder"]).casefold() not in folders:
        raise ValueError("Missing folder")
    path = remote / name
    if path.resolve().parent != remote or path.is_symlink() or path.stat().st_size != item["Size"]:
        raise ValueError("Invalid published path or size")
    data = path.read_bytes()
    if len(data) != item["Size"] or hashlib.sha1(data).hexdigest() != match[1].lower():
        raise ValueError("Published bytes do not match Size and UGC URL")
    return check_source(data, item)


def audit(remote):
    remote = remote.resolve()
    info, tree = remote / "CloudInfo.bson", remote / "CloudFolder.bson"
    raw_info, raw_tree = info.read_bytes(), tree.read_bytes()
    items = decode_exact(raw_info, info.name)
    paths = decode_exact(raw_tree, tree.name)
    folders = {cloud_path(path).casefold() for path in paths.values()}
    if (list(paths) != [str(i) for i in range(len(paths))] or len(folders) != len(paths)
            or any("/" in path[1:] and path.rpartition("/")[0] not in folders for path in folders)):
        raise ValueError("Invalid folder indices, duplicate path or missing parent")
    urls = set()
    sources = []
    for name, item in items.items():
        try:
            result = check_asset(remote, name, item, folders)
            if item["URL"] in urls:
                raise ValueError("Ambiguous published URL")
            urls.add(item["URL"])
            if result != "absent":
                sources.append((item["Name"], result, item["SourceSize"], item["Size"]))
        except ValueError as exc:
            raise ValueError(f"{name}: {exc}") from exc
    if info.read_bytes() != raw_info or tree.read_bytes() != raw_tree:
        raise ValueError("Catalog changed during audit")
    print(f"Byte-exact BSON round trip: {len(folders)} folders, {len(items)} verified files (Size + UGC SHA-1)")
    print(f"Without source fields: {len(items) - len(sources)}")
    for name, result, original, published in sources:
        print(f"{name}: {result}, source {original}, published {published} bytes")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--remote", type=Path, help="Local 286160/remote snapshot")
    args = parser.parse_args()
    try:
        audit(args.remote or steam_remote())
    except (OSError, ValueError, bson.errors.BSONError) as error:
        sys.exit(str(error))
