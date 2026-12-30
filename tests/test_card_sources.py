# /// script
# requires-python = ">=3.11"
# dependencies = ["pypdfium2==5.13.0", "pillow==13.0.0", "pypdf==6.21.4"]
# ///
"""Offline tests for the bilingual source snapshot."""
import hashlib
import json
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import build_atlases as atlas
import card_sources as sources
import split_card_sources as split


class SourceTests(unittest.TestCase):
    def test_extract_native_pixels_and_protect_working_copy(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / "en/atlas.example.jpg"
            source.parent.mkdir()
            image = Image.new("RGB", (11, 5), "blue")
            image.paste("red", (4, 0, 7, 5))
            image.save(source)
            rel = source.relative_to(root).as_posix()
            face = dict(path=rel, box=[4, 0, 7, 5], slot=1, grid=[3, 1], title="A: B?")
            data = dict(schema=1, files={rel: dict(sha256=sources.digest(source))},
                        cards={"a/b/101": {"en": face}}, tiles={}, promos=[])
            index = root / "index.json"
            index.write_text(json.dumps(data))
            snapshot = root / sources.digest(index)[:16]
            snapshot.mkdir()
            index.rename(snapshot / index.name)
            source.parent.rename(snapshot / "en")
            work = root / "work"
            split.export(snapshot, work)
            split.export(snapshot, work)
            result = work / "example/01_101_A_B.png"
            with Image.open(result) as png, Image.open(snapshot / rel) as jpg:
                self.assertEqual(png.tobytes(), jpg.crop(face["box"]).tobytes())
            result.write_bytes(b"manual")
            with self.assertRaisesRegex(ValueError, "refusing to overwrite"):
                split.export(snapshot, work)
            self.assertEqual(result.read_bytes(), b"manual")

    def test_reuse_across_commits_checks_files(self):
        with TemporaryDirectory() as temp:
            root = Path(temp)
            dest = root / "snapshot"
            dest.mkdir()
            path = dest / "x"
            path.write_bytes(b"old")
            report = dict(revision="first", files={"x": {"sha256": sources.digest(path)}})
            (dest / "index.json").write_text(json.dumps(report))
            self.assertEqual(sources.existing(root, report | dict(revision="next")), dest)
            self.assertIsNone(sources.existing(root, report | dict(schema=2)))
            path.write_bytes(b"new")
            with self.assertRaisesRegex(ValueError, "Damaged"):
                sources.existing(root, report)

    def test_identity_uses_parent_and_card_id(self):
        def card(number):
            return dict(GUID="same", Nickname="A", CardID=number)
        save = dict(ObjectStates=[card(100),
                                  dict(Name="Deck", GUID="a", ContainedObjects=[card(201)]),
                                  dict(Name="DeckCustom", GUID="b", ContainedObjects=[card(301)])])
        keys = {100: "same/same/100", 201: "a/same/201", 301: "b/same/301"}
        labels = dict.fromkeys(keys.values(), "A")
        self.assertEqual(atlas.identities(save, labels), keys)
        save["ObjectStates"][1]["GUID"] = "b"
        with self.assertRaises(ValueError):
            atlas.identities(save, labels)

    def test_same_heading_on_swapped_pages(self):
        card = dict(id=210214, title="Древобород", file="WoME.ai", page=34, png="a.png")
        sources.match_page(card, card.copy())
        with self.assertRaisesRegex(ValueError, "page"):
            sources.match_page(card, card | dict(page=33))

    def test_fractional_edges_and_hidden_slot(self):
        size = (2036, 1500)
        cells = [sources.bounds(size, (5, 2), slot) for slot in range(5)]
        self.assertEqual(cells[-1][2], size[0])
        for left, right in zip(cells, cells[1:]):
            self.assertEqual(left[2], right[0])
        with self.assertRaises(ValueError):
            sources.bounds(size, (5, 2), 9)

    def test_wrong_grid_and_empty_slot(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / "blank.jpg"
            Image.new("RGB", (360, 350), "white").save(path)
            with self.assertRaisesRegex(ValueError, "grid"):
                sources.check_slots(path, "shadowFactions", (5, 9), set())
            sources.check_slots(path, "shadowFactions", (9, 5), set())
            with self.assertRaisesRegex(ValueError, "slot 20"):
                sources.check_slots(path, "shadowFactions", (9, 5), {20})

    def test_replaced_file(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / "cache.jpg"
            path.write_bytes(b"old")
            url = "https://steamusercontent.com/ugc/1/" + hashlib.sha1(b"old").hexdigest().upper() + "/"
            sources.check_image(path, url)
            path.write_bytes(b"new")
            with self.assertRaises(ValueError):
                sources.check_image(path, url)

    def test_tile_sides(self):
        tiles, bindings = {}, []
        profile = {k: "url/" + k for k in sources.TILE_KEYS}
        for key in profile:
            guid, field = key.split(".")
            obj = tiles.setdefault(guid, dict(GUID=guid, Name="Custom_Tile", CustomImage={}))
            obj["CustomImage"][field] = profile[key]
            bindings.append([key, guid, "CustomImage." + field])
        save = dict(ObjectStates=list(tiles.values()))
        self.assertEqual(len(sources.tile_bindings(save, bindings, profile)), 12)
        tile = tiles["theHillmenOfDunland"]["CustomImage"]
        tile["ImageURL"], tile["ImageSecondaryURL"] = tile["ImageSecondaryURL"], tile["ImageURL"]
        with self.assertRaisesRegex(ValueError, "Wrong tile side"):
            sources.tile_bindings(save, bindings, profile)


if __name__ == "__main__":
    unittest.main()
