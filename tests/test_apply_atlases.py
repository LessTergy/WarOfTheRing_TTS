# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Offline tests for applying a verified atlas batch."""
import hashlib
import json
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

import bson

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import apply_atlases as app


class ApplyTests(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.key = "atlas.fateOfErebor"
        self.folder = app.ROUTES[self.key]
        self.enterContext(patch.object(app, "ROUTES", {self.key: self.folder}))
        self.old = "https://steamusercontent.com/ugc/123/" + hashlib.sha1(b"old").hexdigest() + "/"
        token = hashlib.sha1(b"new").hexdigest()
        self.url = "https://steamusercontent.com/ugc/456/" + token + "/"
        sha = hashlib.sha256(b"new").hexdigest()
        storage = token + "_RU_fateOfErebor_" + sha[:16] + ".jpg"
        self.row = dict(key=self.key, status="changed", url=self.old, folder=self.folder, sha256=sha)
        self.receipt = dict(key=self.key, account=app.account_key(self.root), folder=self.folder, oldUrl=self.old,
                            url=self.url, storage=storage, size=3, status="verified", ugc="456", sha256=sha)
        (self.root / (sha + ".json")).write_text(json.dumps(self.receipt))
        (self.root / "old.jpg").write_bytes(b"old")
        (self.root / storage).write_bytes(b"new")
        (self.root / "CloudFolder.bson").write_bytes(bson.encode({"0": self.folder}))
        items = {name: dict(URL=url, Name=name, Folder=self.folder, Size=3)
                 for name, url in [("old.jpg", self.old), (storage, self.url)]}
        (self.root / "CloudInfo.bson").write_bytes(bson.encode(items))

    def changes(self):
        return app.replacements([self.row], [self.receipt], self.root, self.root)

    def test_apply_and_repeat(self):
        changes = self.changes()
        profile = json.dumps([[self.key, self.old], ["other", 3]]).encode()
        self.assertEqual(app.update_profile(profile, changes), profile.replace(self.old.encode(), self.url.encode()))
        self.row.update(url=self.url, status="unchanged")
        self.assertEqual(self.changes(), {})
        self.assertEqual(app.update_profile(profile, {}), profile)

    def test_stale_or_unverified_batch(self):
        for field in ("oldUrl", "url", "sha256", "folder", "account", "status"):
            with self.subTest(field=field), self.assertRaises(ValueError):
                app.replacements([self.row], [self.receipt | {field: "wrong"}], self.root, self.root)
        (self.root / self.receipt["storage"]).write_bytes(b"bad")
        with self.assertRaises(ValueError):
            self.changes()

    def test_wrong_ugc_rejected_even_when_catalog_and_receipts_agree(self):
        wrong = self.url.replace("/ugc/456/", "/ugc/457/")
        self.receipt["url"] = wrong
        (self.root / (self.receipt["sha256"] + ".json")).write_text(json.dumps(self.receipt))
        catalog = self.root / "CloudInfo.bson"
        items = bson.decode(catalog.read_bytes())
        items[self.receipt["storage"]]["URL"] = wrong
        catalog.write_bytes(bson.encode(items))
        with self.assertRaisesRegex(ValueError, "Invalid publication URL"):
            self.changes()

    def test_shared_url_and_rollback(self):
        changes = self.changes()
        self.assertEqual(app.reconcile([], changes, [self.old.encode(), self.url.encode()]), [])
        previous = app.reconcile([], changes, [self.url.encode()])
        self.assertEqual(len(previous), 1)
        self.assertEqual(app.reconcile(previous, {}, [self.old.encode()]), [])

    def test_concurrent_edit_and_second_write_failure(self):
        first, second = self.root / "first", self.root / "second"
        original = {first: b"one", second: b"two"}
        updated = {first: b"1", second: b"2"}
        for path, data in original.items():
            path.write_bytes(data)
        second.write_bytes(b"external")
        with self.assertRaises(ValueError):
            app.install(original, updated)
        self.assertEqual(second.read_bytes(), b"external")
        second.write_bytes(b"two")
        replace = Path.replace

        def fail(path, target):
            if target == second:
                raise OSError("locked")
            return replace(path, target)

        with patch.object(Path, "replace", fail), self.assertRaises(OSError):
            app.install(original, updated)
        self.assertEqual({p: p.read_bytes() for p in original}, original)

    def test_tile_sides_cannot_be_swapped(self):
        tile = "theHillmenOfDunland"
        fields = ["ImageURL", "ImageSecondaryURL"]
        keys = [tile + "." + f for f in fields]
        bindings = [[key, "de70d2", "CustomImage." + f] for key, f in zip(keys, fields)]
        profile = dict(zip(keys, ["front", "back"]))
        changes = {keys[0]: {"newUrl": "fixed"}}

        def saves(front, back):
            obj = dict(Name="Custom_Tile", GUID="de70d2", CustomImage=dict(zip(fields, [front, back])))
            return {"en": b"same", "ru": json.dumps(obj).encode()}

        with patch.object(app, "ROUTES", dict.fromkeys(keys)):
            before = saves("front", "back")
            app.verify_builds(before, saves("fixed", "back"), bindings, profile, changes)
            with self.assertRaises(ValueError):
                app.verify_builds(before, saves("back", "fixed"), bindings, profile, changes)

    def test_unrelated_save_change(self):
        def saves(url, back):
            deck = {"FaceURL": url, "BackURL": back}
            return {"en": b"same", "ru": json.dumps({"GUID": "a", "CustomDeck": {"1": deck}}).encode()}
        with self.assertRaises(ValueError):
            app.verify_builds(saves(self.old, "back"), saves(self.url, "changed"),
                              [[self.key, "a", "CustomDeck.1.FaceURL"]], {self.key: self.old}, self.changes())


if __name__ == "__main__":
    unittest.main()
