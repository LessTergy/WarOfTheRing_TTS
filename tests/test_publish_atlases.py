# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Run the Steamworks batch workflow on a temporary catalog with no network."""
import hashlib
import json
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
import apply_atlases as app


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
        client.wait_share.side_effect = range(100, 200)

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

    def test_interrupted_first_upload_reuses_same_handle(self):
        self.http.side_effect = ValueError("wrong bytes")
        with self.assertRaisesRegex(ValueError, "wrong bytes"):
            self.publish()
        self.assertEqual(self.client.share.call_count, 1)
        self.assertEqual(self.info.read_bytes(), bson.encode(self.items))
        self.http.side_effect = None
        self.publish()
        self.assertEqual(self.client.share.call_count, 20)
        urls = [item["URL"] for item in bson.decode(self.info.read_bytes()).values()]
        self.assertEqual(len(set(urls)), len(self.items) + 20)
        self.assertEqual(sum("/ugc/100/" in url for url in urls), 1)

    def test_publication_lifecycle(self):
        # Exercise the real planner, receipts, profile and registry against two local editions.
        root = batch.DIRECTORY
        self.enterContext(patch.object(app, "ROOT", root))
        self.enterContext(patch.object(app, "DIRECTORY", root))
        locales = root / "mod/locales"
        locales.mkdir(parents=True)
        profile = locales / "ru.json"
        registry = root / "mod/legacy-textures.json"
        initial = {r["key"]: r["url"] for r in self.rows}
        shared = initial["atlas.companions"]
        profile.write_text(json.dumps(list(initial.items())))
        (locales / "en.json").write_text(json.dumps([["atlas.companions", shared]]))
        registry.write_text("[]")
        bindings = []
        for key in initial:
            if key.startswith("atlas."):
                bindings.append([key, key, "CustomDeck.1.FaceURL"])
            else:
                tile, side = key.split(".")
                bindings.append([key, tile, "CustomImage." + side])
        (locales / "bindings.json").write_text(json.dumps(bindings))

        def compile_pair(mod, _stage):
            objects = {}
            for key, url in batch.planner.read(mod / "locales/ru.json"):
                if key.startswith("atlas."):
                    objects[key] = dict(GUID=key, CustomDeck={"1": dict(FaceURL=url, BackURL="back")})
                else:
                    tile, side = key.split(".")
                    obj = objects.setdefault(tile, dict(GUID=tile, Name="Custom_Tile", CustomImage={}))
                    obj["CustomImage"][side] = url
            return dict(ru=json.dumps(list(objects.values())).encode(), en=(mod / "locales/en.json").read_bytes())

        self.enterContext(patch.object(app, "compile_pair", compile_pair))

        def cycle(edition, versions, expected_uploads):
            folder = root / "dist/atlases/ru" / edition
            (folder / ".cache").mkdir(parents=True, exist_ok=True)
            manifest = {}
            for key in initial:
                jpg = folder / (key.removeprefix("atlas.") + ".jpg")
                jpg.write_bytes(b"\xff\xd8" + (key + versions.get(key, "")).encode() + b"\xff\xd9")
                manifest[jpg.name] = {"hash": batch.planner.file_hash(jpg)}
            (folder / ".cache/build.json").write_text(json.dumps(manifest))
            rows = batch.planner.plan(root, "ru", edition, ["all"], None, self.remote)
            calls = self.client.share.call_count
            batch.publish(self.client, self.remote, rows, edition, True)
            self.assertEqual(self.client.share.call_count - calls, expected_uploads)
            app.apply(edition, self.remote, True)
            active = dict(batch.planner.read(profile))
            retired = [item["oldUrl"] for item in batch.planner.read(registry)]
            self.assertNotIn(shared, retired)
            self.assertEqual(len(retired), len(set(retired)))
            self.assertFalse(set(retired).intersection(active.values()))
            return active, retired

        first, retired = cycle("with-promos", {}, 20)
        self.assertEqual(set(retired), set(initial.values()) - {shared})
        files = [self.info, self.tree, profile, registry]
        before = [f.read_bytes() for f in files]
        writes = self.client.write.call_count
        cycle("with-promos", {}, 0)
        self.assertEqual(self.client.write.call_count, writes)
        self.assertEqual([f.read_bytes() for f in files], before)
        key = "atlas.fateOfErebor"
        second, retired = cycle("with-promos", {key: "v2"}, 1)
        self.assertIn(first[key], retired)
        third, retired = cycle("with-promos", {key: "v3"}, 1)
        self.assertIn(second[key], retired)
        sides = {"atlas.freeFactions": "standard", "atlas.shadowFactions": "standard"}
        standard, _ = cycle("standard", {key: "v3", **sides}, 2)
        self.assertEqual({k for k in third if standard[k] != third[k]}, set(sides))
        reverted, retired = cycle("with-promos", {}, 0)
        self.assertEqual(reverted, first)
        self.assertIn(third[key], retired)
        self.assertTrue(all(standard[k] in retired for k in sides))
        tile = "theHillmenOfDunland.ImageSecondaryURL"
        changed, _ = cycle("with-promos", {tile: "corrected"}, 1)
        self.assertEqual({k for k in first if first[k] != changed[k]}, {tile})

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
