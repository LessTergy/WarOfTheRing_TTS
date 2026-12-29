# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Exercise the publication boundary with a fake Steam client and no network."""
import ctypes as c
import hashlib
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import share_erebor as trial
import steam_publication as transport


class TrialTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.enterContext(patch.object(trial, "DIRECTORY", self.root))
        self.verify = self.enterContext(patch.object(trial, "verify_url"))
        self.jpg = self.root / "sample.jpg"
        self.jpg.write_bytes(b"\xff\xd8sample\xff\xd9")
        self.sha = trial.planner.file_hash(self.jpg)
        row = dict(status="changed", key="atlas.fateOfErebor", folder="/WarOfTheRing_RU/Cards",
                   file=str(self.jpg), sha256=self.sha, url="old")
        self.enterContext(patch.object(trial.planner, "plan", return_value=[row]))
        for key in trial.cloud_backup.CATALOG:
            (self.root / key).write_bytes(b"catalog")
        hashes = {k: trial.planner.file_hash(self.root / k) for k in trial.cloud_backup.CATALOG}
        self.sizes = {p.name.encode(): p.stat().st_size for p in self.root.iterdir()}
        self.manifest = dict(account=trial.cloud_backup.account_key(self.root),
                             files=trial.cloud_backup.inventory(self.sizes), sha256=hashes)
        self.enterContext(patch.object(trial.cloud_backup, "load_backup", return_value=(self.manifest, {})))
        self.enterContext(patch.object(trial.cloud_backup, "read_catalog"))
        client = self.client = Mock()
        client.exists.return_value = False
        client.inventory.side_effect = lambda: self.sizes.copy()
        client.show_quota.return_value = 100
        client.share.return_value = 123
        client.wait_share.return_value = 456
        client.read_hash.side_effect = lambda key, size: hashes.get(key, self.sha)
        client.write.side_effect = self.write

    def write(self, handle, name, data, size):
        self.assertEqual(trial.planner.read(self.root / "erebor-steam.json")["status"], "pending")
        self.assertNotIn(name, self.sizes)
        self.assertEqual(hashlib.sha256(data).hexdigest(), self.sha)
        self.sizes[name] = size
        return True

    def run_trial(self, execute=True):
        trial.publish(self.client, self.root, self.root, execute)

    def test_preview_conflict_and_stale_backup(self):
        self.run_trial(False)
        self.client.exists.return_value = True
        with self.assertRaises(RuntimeError):
            self.run_trial()
        self.sizes[b"other"] = 1
        with self.assertRaises(ValueError):
            self.run_trial()
        self.client.write.assert_not_called()

    def test_failed_write_blocks_repeat(self):
        self.client.write.side_effect = None
        self.client.write.return_value = False
        with self.assertRaisesRegex(RuntimeError, "FileWrite failed"):
            self.run_trial()
        with self.assertRaisesRegex(RuntimeError, "retry blocked"):
            self.run_trial()
        self.client.write.assert_called_once()
        self.client.share.assert_not_called()

    def test_timeout_blocks_repeat(self):
        self.client.wait_share.side_effect = TimeoutError()
        with self.assertRaises(TimeoutError):
            self.run_trial()
        with self.assertRaisesRegex(RuntimeError, "retry blocked"):
            self.run_trial()
        self.client.write.assert_called_once()
        self.client.share.assert_called_once()

    def test_https_retry_never_resends(self):
        self.verify.side_effect = [ValueError("mismatch"), None, None]
        with self.assertRaisesRegex(ValueError, "mismatch"):
            self.run_trial()
        self.run_trial()
        self.run_trial()
        self.client.write.assert_called_once()
        self.client.share.assert_called_once()
        record = trial.planner.read(self.root / "erebor-steam.json")
        self.assertEqual(record["status"], "verified")
        self.assertIn("/ugc/456/", record["url"])
        self.assertTrue(record["url"].startswith("https://steamusercontent-a.akamaihd.net/"))

    def test_callback_identity_and_cleanup(self):
        done = transport.Completed(123, transport.FILE_SHARED, c.sizeof(transport.Shared))
        event = transport.Callback(1, transport.CALL_COMPLETED, c.addressof(done), c.sizeof(done))
        self.client.next_event.side_effect = lambda pipe, dst: c.memmove(dst, c.byref(event), c.sizeof(event))
        shared = transport.Shared(1, 456, b"wrong")
        self.client.result.side_effect = lambda pipe, call, dst, size, kind, err: c.memmove(dst, c.byref(shared), size)
        with self.assertRaisesRegex(RuntimeError, "Invalid FileShare"):
            trial.Publisher.wait_share(self.client, 1, 123, b"expected")
        self.assertEqual(trial.Publisher.wait_share(self.client, 1, 123, b"wrong"), 456)
        self.assertEqual(self.client.release.call_count, 2)


if __name__ == "__main__":
    unittest.main()
