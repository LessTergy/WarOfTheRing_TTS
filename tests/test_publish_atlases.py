# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Run the Steamworks batch workflow on a temporary catalog with no network."""
import hashlib
import sys
import unittest
from contextlib import nullcontext
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import Mock, patch

import bson

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import publish_atlases as batch
import publish_cards as menu


class BatchTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.enterContext(patch.object(batch, "DIRECTORY", root))
        self.enterContext(patch.object(batch.backup, "BACKUPS", root / "backups"))
        self.http = self.enterContext(patch.object(batch, "verify_url"))
        self.remote = root / "42/286160/remote"
        self.remote.mkdir(parents=True)
        folders = ["WarOfTheRing_RU", "WarOfTheRing_RU/Cards", "WarOfTheRing_RU/Cards/Warriors DLC",
                   "WarOfTheRing_ENG", "WarOfTheRing_Common", "WarOfTheRing_Common/Cards"]
        self.tree = self.remote / "CloudFolder.bson"
        folders.insert(4, "WarOfTheRing_RU/Cards/Warriors DLC/Factions")
        self.tree.write_bytes(bson.encode({str(i): f.replace("/", "\\") for i, f in enumerate(folders)}))
        self.info = self.remote / batch.INFO
        self.items = {}
        self.rows = []
        for i, (key, folder) in enumerate([*batch.ROUTES.items(), ("common", folders[-1]), ("en", folders[3])]):
            data = key.encode()
            token = hashlib.sha1(data).hexdigest().upper()
            name = key + ".jpg"
            storage = token + "_" + name
            (self.remote / storage).write_bytes(data)
            url = f"https://steamusercontent.com/ugc/{i+1}/{token}/"
            self.items[storage] = dict(Name=name, Size=len(data), URL=url, Date="today",
                                       Folder=folder.replace("/", "\\"), Unknown=bson.Int64(1))
            if key in batch.ROUTES:
                path = root / name
                path.write_bytes(b"\xff\xd8" + data + b"\xff\xd9")
                self.rows.append(dict(key=key, folder=folder, language="ru", status="changed",
                                      file=str(path), sha256=batch.planner.file_hash(path), url=url))
        self.info.write_bytes(bson.encode(self.items))
        client = self.client = Mock()
        client.inventory.side_effect = lambda: {p.name.encode(): p.stat().st_size for p in self.remote.iterdir()}
        client.read_hash.side_effect = lambda k, size: batch.planner.file_hash(self.remote / k)
        client.show_quota.return_value = 10**8
        client.exists.side_effect = lambda handle, k: (self.remote / k.decode()).exists()
        client.write.side_effect = lambda handle, k, data, size: (self.remote / k.decode()).write_bytes(data)
        client.share.return_value = 123
        client.wait_share.side_effect = range(100, 120)

    def publish(self, execute=True):
        batch.publish(self.client, self.remote, self.rows, "with-promos", execute)

    def interactive(self, answer):
        self.enterContext(patch.object(menu, "build"))
        self.apply = self.enterContext(patch.object(menu, "apply"))
        self.enterContext(patch.object(batch.steam, "installation", return_value=(None, None)))
        self.enterContext(patch.object(batch.steam, "load_client"))
        self.enterContext(patch.object(batch, "Publisher", return_value=self.client))
        self.enterContext(patch.object(batch.steam, "session", side_effect=lambda *_: nullcontext(self.remote)))
        self.enterContext(patch.object(batch.planner, "plan", side_effect=lambda *_: [dict(r) for r in self.rows]))
        self.enterContext(patch("builtins.input", side_effect=answer))
        menu.review("with-promos")

    def test_interactive_cancel(self):
        self.interactive(["0"])
        self.client.write.assert_not_called()
        self.apply.assert_not_called()

    def test_interactive_stale_preview(self):
        def change(_):
            self.rows[0]["status"] = "unchanged"
            return "1"
        with self.assertRaisesRegex(ValueError, "plan changed"):
            self.interactive(change)
        self.client.write.assert_not_called()
        self.apply.assert_not_called()

    def test_interactive_publish_and_apply(self):
        self.interactive(["1"])
        self.assertEqual(self.client.share.call_count, 20)
        self.apply.assert_called_once_with("with-promos", self.remote, True)

    def test_interactive_failed_upload(self):
        self.http.side_effect = ValueError("wrong bytes")
        with self.assertRaisesRegex(ValueError, "wrong bytes"):
            self.interactive(["1"])
        self.apply.assert_not_called()
        self.assertEqual(self.info.read_bytes(), bson.encode(self.items))

    def test_interactive_unchanged(self):
        for row in self.rows:
            row["status"] = "unchanged"
        self.interactive([])
        self.client.write.assert_not_called()
        self.apply.assert_not_called()

    def test_preview_repeat_and_isolation(self):
        tree = self.tree.read_bytes()
        self.publish(False)
        self.client.write.assert_not_called()
        self.publish()
        self.publish()
        self.assertEqual(self.client.share.call_count, 20)
        self.assertEqual(self.client.write.call_count, 21)
        self.assertEqual(self.http.call_count, 20)
        self.assertEqual(self.tree.read_bytes(), tree)
        items = bson.decode(self.info.read_bytes())
        for k, v in self.items.items():
            self.assertEqual(items.pop(k), v)
        folders = [r["Folder"] for r in items.values()]
        self.assertEqual(folders.count(r"WarOfTheRing_RU\Cards"), 6)
        self.assertEqual(folders.count(r"WarOfTheRing_RU\Cards\Warriors DLC"), 2)
        self.assertEqual(folders.count(r"WarOfTheRing_RU\Cards\Warriors DLC\Factions"), 12)

    def test_refuse_all_before_first_send(self):
        for folder in ("/WarOfTheRing_Common/Cards", "/WarOfTheRing_ENG", "/Unknown", batch.WARRIORS):
            self.rows[0]["folder"] = folder
            with self.assertRaises(ValueError):
                self.publish()
        self.client.write.assert_not_called()

    def test_resume_after_https_failure(self):
        self.http.side_effect = [None, ValueError("wrong bytes")]
        with self.assertRaises(ValueError):
            self.publish()
        self.assertEqual(self.client.share.call_count, 2)
        self.assertEqual(self.info.read_bytes(), bson.encode(self.items))
        self.http.side_effect = None
        self.publish()
        self.assertEqual(self.client.share.call_count, 20)

    def test_no_retry_after_unknown_result(self):
        self.client.wait_share.side_effect = TimeoutError()
        with self.assertRaises(TimeoutError):
            self.publish()
        with self.assertRaisesRegex(RuntimeError, "retry blocked"):
            self.publish()
        self.client.share.assert_called_once()

    def test_unchanged_files_skipped(self):
        for row in self.rows:
            row["status"] = "unchanged"
        self.publish()
        self.client.write.assert_not_called()
        self.rows[0]["status"] = "changed"
        self.publish()
        self.client.share.assert_called_once()


if __name__ == "__main__":
    unittest.main()
