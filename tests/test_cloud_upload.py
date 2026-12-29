# /// script
# requires-python = ">=3.12"
# dependencies = ["pymongo==4.20.3", "pillow==13.0.0"]
# ///
"""Isolated B2.2 tests. No desktop interaction, network or live Steam directory."""
import hashlib
import json
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import Mock, patch

import bson
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import upload_atlases as upload
from cloud_manager import CloudManager, Label, next_action


class NavigationTests(unittest.TestCase):
    def setUp(self):
        self.image = Image.new("RGB", (850, 1300))
        self.rows = [
            Label("UploadFile...", 545, 54, 174), Label("Cloud", 132, 318, 89),
            Label("WarOfTheRing_Common", 189, 600, 393), Label("Cards", 220, 676, 85),
            Label("WarOfTheRing_ENG", 189, 752, 320), Label("WarOfTheRing_RU", 189, 828, 298),
            Label("Cards", 220, 904, 85), Label("WarriorsDLC", 252, 980, 180)]
        draw = ImageDraw.Draw(self.image)
        for y in (318, 676, 980):
            draw.rectangle((30, y-32, 800, y+32), outline=(200, 111, 29))

    def test_only_selected_ru_branch_can_upload(self):
        self.assertEqual(next_action(self.image, self.rows, upload.CARDS), ("select", (262, 904)))
        self.assertEqual(next_action(self.image, self.rows, upload.FACTIONS), ("upload", (632, 54)))
        with self.assertRaises(ValueError):
            next_action(self.image, self.rows, "/WarOfTheRing_Common/Cards")
        with self.assertRaises(RuntimeError):
            next_action(self.image, self.rows + [self.rows[-1]], upload.FACTIONS)
        with self.assertRaises(RuntimeError):
            next_action(self.image, self.rows[:-2], upload.CARDS)

    def test_native_picker_requires_exact_path_and_foreground(self):
        manager = CloudManager.__new__(CloudManager)
        manager.window, manager.process = 1, 200
        manager.open_dialog = Mock()
        manager.pid = Mock(return_value=200)
        gui = manager.gui = Mock()
        gui.GetForegroundWindow.return_value = 2
        gui.GetClassName.side_effect = {2: "#32770", 3: "Edit"}.__getitem__
        gui.GetParent.return_value = 4
        gui.GetDlgCtrlID.side_effect = {4: 1148, 3: 1001}.__getitem__
        gui.EnumChildWindows.side_effect = lambda dialog, callback, data: callback(3, data)
        gui.GetDlgItem.return_value = 5
        path = Path("atlas.jpg")
        prepare = Mock()
        gui.GetDlgItemText.side_effect = ["Открыть", "wrong.jpg"]
        with self.assertRaises(RuntimeError):
            manager.submit(upload.CARDS, path, prepare)
        prepare.assert_not_called()
        gui.PostMessage.assert_not_called()
        gui.GetDlgItemText.side_effect = ["&Open", str(path), str(path)]
        manager.submit(upload.CARDS, path, prepare)
        prepare.assert_called_once()
        gui.PostMessage.assert_called_once_with(5, 245, 0, 0)


class TransferTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.remote = root / "remote"
        self.remote.mkdir()
        self.directory = root / "publication"
        self.directory.mkdir()
        self.items = {}
        self.manager = Mock()
        self.rows = []
        for name, folder in [("companions", upload.CARDS), ("freeFactions", upload.FACTIONS)]:
            path = root / (name + ".jpg")
            path.write_bytes(name.encode())
            self.rows.append(dict(key="atlas." + name, language="ru", folder=folder,
                                  sha256=upload.planner.file_hash(path), file=str(path), status="changed"))
        folders = {"0": upload.CARDS[1:], "1": upload.FACTIONS[1:]}
        (self.remote / "CloudFolder.bson").write_bytes(bson.encode(folders))
        self.write_inventory()
        self.manager.submit.side_effect = self.submit
        sleep = patch.object(upload.time, "sleep")
        sleep.start()
        self.addCleanup(sleep.stop)
        http = patch.object(upload.http.client, "HTTPSConnection")
        self.http = http.start()
        self.addCleanup(http.stop)
        self.response = self.http.return_value.getresponse.return_value
        self.response.status = 200
        self.response.read.side_effect = lambda size: next(
            Path(r["file"]).read_bytes() for r in self.rows if Path(r["file"]).stat().st_size == size - 1)

    def write_inventory(self):
        (self.remote / "CloudInfo.bson").write_bytes(bson.encode(self.items))

    def submit(self, folder, path, before_send):
        before_send()
        token = hashlib.sha1(path.read_bytes()).hexdigest().upper()
        url = f"https://steamusercontent-a.akamaihd.net/ugc/123/{token}/"
        self.items[path.name] = dict(Folder=folder[1:], Name=path.name, URL=url)
        self.write_inventory()

    def run_upload(self, execute=True):
        upload.transfer(self.rows, self.remote, self.directory, execute, self.manager)

    def test_no_upload_without_verified_changes(self):
        self.run_upload(False)
        self.assertEqual(list(self.directory.iterdir()), [])
        self.rows[1]["status"] = "unknown"
        with self.assertRaises(ValueError):
            self.run_upload()
        self.rows[1].update(status="changed", folder="/WarOfTheRing_ENG/Cards")
        with self.assertRaises(ValueError):
            self.run_upload()
        for row in self.rows:
            row["status"] = "unchanged"
        self.run_upload()
        self.manager.submit.assert_not_called()

    def test_restart_after_first_upload(self):
        self.response.status = 503
        with self.assertRaises(RuntimeError):
            self.run_upload()
        journal = self.directory / "uploads.json"
        self.assertEqual(next(iter(json.loads(journal.read_text()).values()))["status"], "pending")
        self.response.status = 200
        self.run_upload()
        self.run_upload()
        self.assertEqual([call.args[0] for call in self.manager.submit.call_args_list],
                         [upload.CARDS, upload.FACTIONS])
        self.assertEqual([r["status"] for r in json.loads(journal.read_text()).values()],
                         ["verified", "verified"])

    def test_uncertain_submission_blocks_duplicates(self):
        def lost(folder, path, before_send):
            before_send()
            raise RuntimeError("interrupted")
        self.manager.submit.side_effect = lost
        with self.assertRaisesRegex(RuntimeError, "interrupted"):
            self.run_upload()
        with self.assertRaisesRegex(RuntimeError, "retry blocked"):
            self.run_upload()
        self.manager.submit.assert_called_once()

    def test_mismatched_cdn_bytes_never_confirmed(self):
        self.response.read.side_effect = lambda size: bytes(size - 1)
        with self.assertRaisesRegex(ValueError, "content mismatch"):
            self.run_upload()
        self.assertNotIn("verified", (self.directory / "uploads.json").read_text())

    def test_existing_file_in_wrong_folder_is_never_reused_or_moved(self):
        self.submit("WarOfTheRing_Common/Cards", Path(self.rows[0]["file"]), lambda: None)
        with self.assertRaisesRegex(ValueError, "outside target"):
            self.run_upload()
        self.manager.submit.assert_not_called()


if __name__ == "__main__":
    unittest.main()
