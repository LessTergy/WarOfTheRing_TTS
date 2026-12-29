# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Exercise registration against a disposable catalog, including concurrent edits."""
import hashlib
import json
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import Mock, patch

import bson

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import register_erebor as reg


class RegisterTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.enterContext(patch.object(reg, "DIRECTORY", root))
        self.enterContext(patch.object(reg.planner, "ROOT", root))
        self.enterContext(patch.object(reg.backup, "BACKUPS", root / "backups"))
        self.remote = root / "42/286160/remote"
        self.remote.mkdir(parents=True)
        self.info = self.remote / reg.INFO
        self.tree = self.remote / reg.TREE
        self.tree.write_bytes(bson.encode({"0": "WarOfTheRing_RU", "1": reg.FOLDER}))
        url = "https://steamusercontent-a.akamaihd.net/ugc/"
        old = b"old"
        token = hashlib.sha1(old).hexdigest().upper()
        key = token + "_TFoE_Cards.jpg"
        (self.remote / key).write_bytes(old)
        active = url + "123/" + token + "/"
        item = dict(URL=active, Name="TFoE_Cards.jpg", Size=3, Folder=reg.FOLDER,
                    Date="yesterday", FutureField=bson.Int64(7))
        self.original = bson.encode({key: item})
        self.info.write_bytes(self.original)
        profile = root / "mod/locales/ru.json"
        profile.parent.mkdir(parents=True)
        profile.write_text(json.dumps([[reg.KEY, active]]))
        self.client = Mock()
        self.client.inventory.side_effect = lambda: {p.name.encode(): p.stat().st_size
                                                     for p in self.remote.iterdir()}
        self.client.read_hash.side_effect = lambda k, size: reg.planner.file_hash(self.remote / k)
        self.client.write_info.side_effect = self.info.write_bytes
        hashes = {k: reg.planner.file_hash(self.remote / k) for k in reg.backup.CATALOG}
        before = reg.backup.create(self.remote, self.client.inventory(), hashes)
        data = b"new"
        jpg = root / "dist/atlases/ru/standard/fateOfErebor.jpg"
        jpg.parent.mkdir(parents=True)
        jpg.write_bytes(data)
        token = hashlib.sha1(data).hexdigest().upper()
        sha = reg.backup.digest(data)
        self.storage = token + "_RU_fateOfErebor_" + sha[:16] + ".jpg"
        (self.remote / self.storage).write_bytes(data)
        self.snapshot = reg.backup.create(self.remote, self.client.inventory(), hashes)
        self.receipt = dict(status="verified", key=reg.KEY, folder="/WarOfTheRing_RU/Cards",
                            backup=before.name, storage=self.storage, size=3, sha256=sha, oldUrl=active,
                            url=url + "456/" + token + "/", ugc="456")
        self.source = root / "erebor-steam.json"
        reg.save(self.source, self.receipt)

    def run_registration(self, execute=True):
        reg.register(self.client, self.remote, self.snapshot, execute)

    def test_preview_add_and_repeat(self):
        tree = self.tree.read_bytes()
        self.run_registration(False)
        self.client.write_info.assert_not_called()
        self.run_registration()
        self.run_registration()
        self.client.write_info.assert_called_once()
        self.assertEqual(self.tree.read_bytes(), tree)
        items = bson.decode(self.info.read_bytes())
        entry = items.pop(self.storage)
        self.assertEqual(bson.encode(items), self.original)
        self.assertEqual(entry["URL"], self.receipt["url"])
        self.assertEqual(entry["Folder"], reg.FOLDER)

    def test_untrusted_receipt(self):
        for change in (dict(status="shared"), dict(folder="/Other"), dict(url="bad"),
                       dict(sha256="wrong"), dict(oldUrl="wrong"), dict(storage="other")):
            reg.save(self.source, self.receipt | change)
            with self.subTest(change=change), self.assertRaises(ValueError):
                self.run_registration()
        self.client.write_info.assert_not_called()

    def test_edit_before_write(self):
        save = reg.save
        changed = self.original.replace(b"yesterday", b"tomorrow!")

        def edit(path, record):
            save(path, record)
            self.info.write_bytes(changed)

        with patch.object(reg, "save", side_effect=edit), self.assertRaises(ValueError):
            self.run_registration()
        self.assertEqual(self.info.read_bytes(), changed)
        self.client.write_info.assert_not_called()

    def test_uncertain_write_cannot_repeat(self):
        self.client.write_info.side_effect = TimeoutError()
        with self.assertRaises(TimeoutError):
            self.run_registration()
        with self.assertRaises(ValueError):
            self.run_registration()
        self.client.write_info.assert_called_once()


if __name__ == "__main__":
    unittest.main()
