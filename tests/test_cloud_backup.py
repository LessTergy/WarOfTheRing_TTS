# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Exercise backup and isolated restore without a Steam session."""
import hashlib
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

import bson

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import cloud_backup as backup


class BackupTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.enterContext(patch.multiple(backup, BACKUPS=root / "backups", RESTORES=root / "restores"))
        self.remote = root / "42/286160/remote"
        self.remote.mkdir(parents=True)
        data = b"original"
        digest = hashlib.sha1(data).hexdigest()
        name = digest + "_sample.jpg"
        item = dict(Name="sample.jpg", Date="today", Folder="Cards", Size=len(data),
                    URL=f"https://steamusercontent.com/ugc/123/{digest}/", Extra=bson.Int64(1))
        self.files = {"CloudFolder.bson": bson.encode({"0": "Cards"}),
                      "CloudInfo.bson": bson.encode({name: item}), name: data, "other": b"unindexed"}
        for key, content in self.files.items():
            (self.remote / key).write_bytes(content)
        self.sizes = {key.encode(): len(v) for key, v in self.files.items()}
        self.hashes = {key: backup.digest(self.files[key]) for key in backup.CATALOG}

    def create(self):
        return backup.create(self.remote, self.sizes, self.hashes)

    def test_exact_restore_never_replaces_files(self):
        directory = self.create()
        manifest, raw = backup.load_backup(directory)
        self.assertEqual(manifest["files"], {k: len(v) for k, v in self.files.items()})
        backup.check_current(manifest, self.remote, self.sizes, self.hashes)
        first = backup.restore(directory)
        self.assertEqual(set(raw), set(backup.CATALOG))
        (first / "CloudInfo.bson").write_bytes(b"edited")
        second = backup.restore(directory)
        self.assertNotEqual(first, second)
        self.assertEqual((first / "CloudInfo.bson").read_bytes(), b"edited")
        self.assertEqual({p.name: p.read_bytes() for p in second.iterdir()},
                         {k: self.files[k] for k in backup.CATALOG})
        self.assertEqual({p.name: p.read_bytes() for p in self.remote.iterdir()}, self.files)

    def test_corrupt_backup_rejected_before_restore(self):
        for name in (*backup.CATALOG, "manifest.json"):
            with self.subTest(name=name):
                path = self.create() / name
                data = bytearray(path.read_bytes())
                data[-1] ^= 1
                path.write_bytes(data)
                with self.assertRaises(ValueError):
                    backup.restore(path.parent)
                self.assertFalse(backup.RESTORES.exists())

    def test_same_size_edit_during_backup(self):
        original = backup.load_backup
        path = self.remote / "CloudInfo.bson"
        changed = path.read_bytes().replace(b"today", b"later")

        def edit(directory):
            path.write_bytes(changed)
            return original(directory)

        with patch.object(backup, "load_backup", side_effect=edit):
            with self.assertRaisesRegex(ValueError, "concurrent edit"):
                self.create()
        self.assertEqual(path.read_bytes(), changed)
        self.assertEqual(list(backup.BACKUPS.iterdir()), [])

    def test_stale_snapshot_and_wrong_account(self):
        manifest, _ = backup.load_backup(self.create())
        with self.assertRaisesRegex(ValueError, "account"):
            backup.check_current(manifest, Path("43/286160/remote"), self.sizes, self.hashes)
        with self.assertRaisesRegex(ValueError, "changed"):
            backup.check_current(manifest, self.remote, self.sizes | {b"new": 1}, self.hashes)
        with self.assertRaisesRegex(ValueError, "changed"):
            backup.check_current(manifest, self.remote, self.sizes, self.hashes | {"CloudInfo.bson": "new"})
        (self.remote / "other").unlink()
        with self.assertRaisesRegex(ValueError, "Local inventory"):
            backup.check_current(manifest, self.remote, self.sizes, self.hashes)


if __name__ == "__main__":
    unittest.main()
