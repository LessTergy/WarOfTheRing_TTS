"""Offline tests for B2.1 using synthetic Steam metadata and local B1 outputs."""
import hashlib
import json
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

import bson

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import plan_atlases as planner


class PublicationPlanTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.remote = self.root / "remote"
        self.remote.mkdir()
        self.locale = self.root / "mod/locales/ru.json"
        self.locale.parent.mkdir(parents=True)
        self.history = self.root / "dist/atlas-publication/confirmed.json"
        self.profile, self.items = [], {}
        self.original = {"freeFactions": b"original A", "shadowFactions": b"original B"}
        for name, data in self.original.items():
            token = hashlib.sha1(data).hexdigest().upper()
            url = f"https://steamusercontent-a.akamaihd.net/ugc/123/{token}/"
            self.profile.append(["atlas." + name, url])
            filename = name + ".jpg"
            (self.remote / filename).write_bytes(data)
            self.items[filename] = dict(URL=url, Folder=r"RU\Cards", Size=len(data))
        self.locale.write_text(json.dumps(self.profile))
        (self.remote / "CloudFolder.bson").write_bytes(bson.encode({"0": r"RU\Cards", "1": "Other"}))
        self.save_inventory()
        self.build(self.original)

    def save_inventory(self):
        (self.remote / "CloudInfo.bson").write_bytes(bson.encode(self.items))

    def build(self, cards, edition="standard"):
        folder = self.root / "dist/atlases/ru" / edition
        (folder / ".cache").mkdir(exist_ok=True, parents=True)
        manifest = {}
        for name, data in cards.items():
            jpg = folder / (name + ".jpg")
            jpg.write_bytes(data)
            manifest[jpg.name] = {"hash": hashlib.sha256(data).hexdigest()}
        (folder / ".cache/build.json").write_text(json.dumps(manifest))
        return folder

    def plan(self, *names, folder=None, edition="standard"):
        return planner.plan(self.root, "ru", edition, list(names) or ["all"], folder, self.remote)

    def snapshot(self):
        return {p: p.read_bytes() for p in self.root.rglob("*") if p.is_file()}

    def test_initial_and_unchanged_do_not_write(self):
        before = self.snapshot()
        rows = self.plan(folder="/RU/Cards")
        self.assertEqual([r["status"] for r in rows], ["unchanged", "unchanged"])
        self.assertEqual(self.plan(), rows)
        self.assertEqual(before, self.snapshot())

    def test_only_one_changed_and_promo_selection(self):
        self.build(dict(self.original, freeFactions=b"updated"))
        self.build(dict(self.original, shadowFactions=b"promo"), "with-promos")
        self.assertEqual([r["status"] for r in self.plan()], ["changed", "unchanged"])
        self.assertEqual([r["status"] for r in self.plan(edition="with-promos")], ["unchanged", "changed"])
        self.assertEqual(self.plan("atlas.freeFactions")[0]["status"], "changed")
        self.assertEqual(len(self.plan("shadowFactions")), 1)

    def test_missing_different_and_invalid_folders(self):
        for path in ("/Other", "/Missing"):
            self.assertEqual(self.plan(folder=path)[0]["status"], "unknown")
        for path in ("/", "RU/../Cards", "RU//Cards", "C:/Cards"):
            with self.assertRaises(ValueError):
                self.plan(folder=path)

    def test_journal_requires_exact_active_mapping(self):
        name = "freeFactions"
        first = self.plan(name)[0]
        self.history.parent.mkdir()
        (self.remote / (name + ".jpg")).unlink()
        for field in ("language", "key", "url", "folder"):
            self.history.write_text(json.dumps([{**first, field: "other"}]))
            self.assertEqual(self.plan(name)[0]["status"], "unknown")
        self.history.write_text(json.dumps([{**first, "sha256": "0"*64}, first]))
        self.assertEqual(self.plan(name)[0]["status"], "unchanged")

    def test_untrusted_or_missing_data_not_selected(self):
        (self.remote / "freeFactions.jpg").write_bytes(b"modified A")
        self.assertEqual(self.plan()[0]["status"], "unknown")
        self.profile[1][1] = "https://example.com/image.jpg"
        self.locale.write_text(json.dumps(self.profile))
        self.assertEqual(self.plan()[1]["status"], "unknown")
        (self.remote / "CloudInfo.bson").write_bytes(b"bad")
        self.assertEqual(self.plan()[0]["status"], "unknown")

    def test_duplicate_mapping_and_invalid_build(self):
        self.items["duplicate.jpg"] = self.items["freeFactions.jpg"]
        self.save_inventory()
        folder = self.build(self.original)
        (folder / "shadowFactions.jpg").write_bytes(b"not from B1")
        self.assertEqual([r["status"] for r in self.plan()], ["unknown", "unknown"])
        for names in [("../bad",), ("freeFactions", "atlas.freeFactions"), ("all", "shadowFactions")]:
            with self.assertRaises(ValueError):
                self.plan(*names)


if __name__ == "__main__":
    unittest.main()
