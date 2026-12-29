"""Verify public Steam UGC bytes without client credentials."""
import hashlib
import http.client
from urllib.parse import urlsplit

import plan_atlases as planner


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
