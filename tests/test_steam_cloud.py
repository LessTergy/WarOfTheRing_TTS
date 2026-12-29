# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Exercise the Steamworks read boundary without Steam or a live account."""
import ctypes
import hashlib
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import Mock

import bson

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import check_steam_cloud as cloud


class SteamReadTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.steam = Path(temp.name)
        self.remote = self.steam / "userdata/42/286160/remote"
        self.remote.mkdir(parents=True)
        data = b"example atlas"
        url = "https://steamusercontent-a.akamaihd.net/ugc/123/" + hashlib.sha1(data).hexdigest() + "/"
        self.urls = {"atlas.sample": url}
        item = dict(URL=url, Folder="Cards", Size=len(data))
        self.files = {b"sample.jpg": data, b"CloudInfo.bson": bson.encode({"sample.jpg": item}),
                      b"CloudFolder.bson": bson.encode({"0": "Cards"})}
        for name, value in self.files.items():
            (self.remote / name.decode()).write_bytes(value)

        # Binding any write method would fail at construction.
        dll = Mock(spec_set=["SteamAPI_" + name for name in (
            "InitFlat", "Shutdown", "SteamUtils_v010", "ISteamUtils_GetAppID", "SteamUser_v023",
            "ISteamUser_BLoggedOn", "ISteamUser_GetSteamID", "SteamRemoteStorage_v016",
            "ISteamRemoteStorage_IsCloudEnabledForAccount", "ISteamRemoteStorage_IsCloudEnabledForApp",
            "ISteamRemoteStorage_GetQuota", "ISteamRemoteStorage_GetFileCount",
            "ISteamRemoteStorage_GetFileNameAndSize", "ISteamRemoteStorage_FilePersisted",
            "ISteamRemoteStorage_FileRead")])
        self.reader = cloud.Reader(dll)
        self.reader.init_flat.return_value = 0
        self.reader.app_id.return_value = cloud.APP_ID
        self.reader.steam_id.return_value = (1 << 32) + 42
        self.reader.count.return_value = len(self.files)
        self.reader.entry.side_effect = self.entry
        self.reader.file_read.side_effect = self.read

    def entry(self, handle, index, size):
        name = list(self.files)[index]
        ctypes.cast(size, ctypes.POINTER(ctypes.c_int32))[0] = len(self.files[name])
        return name

    def read(self, handle, name, buffer, size):
        ctypes.memmove(buffer, self.files[name], size)
        return size

    def probe(self):
        cloud.probe(self.reader, self.steam, self.urls)

    def test_verified_read_and_cleanup(self):
        here = Path.cwd()
        self.probe()
        self.reader.shutdown.assert_called_once()
        self.assertEqual(Path.cwd(), here)
        self.assertEqual(self.files, {p.name.encode(): p.read_bytes() for p in self.remote.iterdir()})

    def test_init_failure(self):
        self.reader.init_flat.return_value = 2
        with self.assertRaisesRegex(RuntimeError, "InitFlat"):
            self.probe()
        self.reader.shutdown.assert_not_called()
        self.reader.file_read.assert_not_called()

    def test_invalid_context_stops_before_read(self):
        for method in ("app_id", "logged_on", "storage", "account_enabled", "app_enabled", "quota"):
            with self.subTest(method=method):
                fn = getattr(self.reader, method)
                previous = fn.return_value
                fn.return_value = 0
                with self.assertRaises(RuntimeError):
                    self.probe()
                fn.return_value = previous
        self.reader.file_read.assert_not_called()

    def test_short_read_and_unpersisted_file(self):
        self.reader.file_read.side_effect = None
        self.reader.file_read.return_value = 1
        with self.assertRaisesRegex(RuntimeError, "Incomplete"):
            self.probe()
        self.reader.persisted.return_value = False
        with self.assertRaisesRegex(RuntimeError, "Not persisted"):
            self.probe()
        self.assertEqual(self.reader.shutdown.call_count, 2)

    def test_remote_difference(self):
        self.files[b"sample.jpg"] = b"different"
        with self.assertRaisesRegex(RuntimeError, "SHA-256"):
            self.probe()

    def test_inventory_changed(self):
        self.reader.count.side_effect = [3, 2]
        with self.assertRaisesRegex(RuntimeError, "file list changed"):
            self.probe()


if __name__ == "__main__":
    unittest.main()
