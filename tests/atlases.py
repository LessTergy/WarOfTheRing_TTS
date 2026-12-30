"""Run with the same Python environment as tool/python/build_atlases.py."""
import os
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import build_atlases as atlas
import card_png
import community_sync as sync
import illustrator_export
from faction_tiles import FIELDS, TILES, tile_sources
from PIL import Image, ImageCms, JpegImagePlugin


class AtlasTests(unittest.TestCase):
    def setUp(self):
        self.profile = [["atlas.sample", "template"]]
        self.pages = {"sample.ai": [701, 700]}
        self.labels = {"deck/a/700": "Second", "deck/b/701": "First"}
        self.save = {"ObjectStates": [{
            "GUID": "deck",
            "CustomDeck": {"7": {"FaceURL": "template", "NumWidth": 2, "NumHeight": 2}},
            "ContainedObjects": [
                {"GUID": "a", "CardID": 700, "Nickname": "Second / Other"},
                {"GUID": "b", "CardID": 701, "Nickname": "First / Other"},
            ],
        }]}

    def catalog(self):
        return atlas.catalog(self.save, self.profile, self.pages, self.labels)[0]["sample"]

    def test_printed_titles_ignore_search_names(self):
        self.labels["deck/a/700"] = "One / Two (Title)"
        cards = self.catalog()["cards"]
        self.assertEqual(cards[0]["title"], "One / Two (Title)")
        self.assertEqual(cards[1]["title"], "First")

    def test_bad_slots(self):
        for invalid in [700, 703, 704]:
            with self.subTest(card_id=invalid), self.assertRaises(ValueError):
                self.save["ObjectStates"][0]["ContainedObjects"][1]["CardID"] = invalid
                self.labels = {"deck/a/700": "Second", f"deck/b/{invalid}": "First"}
                self.pages["sample.ai"][0] = invalid
                self.catalog()

    def test_wrong_edition(self):
        self.profile[0][1] = "different"
        with self.assertRaisesRegex(ValueError, "unknown atlas"):
            self.catalog()

    def test_layout_and_hidden_face(self):
        with TemporaryDirectory() as tmp:
            folder = Path(tmp)
            out = folder / "output"
            out.mkdir()
            Image.new("RGB", (112, 200), "blue").save(folder / "sample.jpg")
            entry = self.catalog()
            for card in entry["cards"].values():
                card["png"] = f"{card['page']}.png"
                color = "red" if card["page"] == 1 else "green"
                Image.new("RGB", (56, 100), color).save(out / card["png"])
            atlas.build("sample", entry, folder, out)
            self.assertEqual(len(list(out.rglob("*.png"))), 2)
            card = atlas.read(out / "sample.json")["slots"]["1"]
            with Image.open(out / card["png"]) as png:
                self.assertEqual(png.format, "PNG")
                self.assertEqual(png.size, (56, 100))
                self.assertEqual(png.getpixel((0, 0)), (255, 0, 0))
            with Image.open(out / "sample.jpg") as image:
                self.assertGreater(image.getpixel((28, 50))[1], 120)
                self.assertGreater(image.getpixel((84, 50))[0], 240)
                self.assertGreater(image.getpixel((84, 150))[2], 240)

    def test_native_png_collection(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            folder = root / "22" / "300ppi"
            folder.mkdir(parents=True)
            target = root / "cards" / "example.png"
            source = folder / "card-22.png"
            with self.assertRaisesRegex(ValueError, "Expected one PNG"):
                illustrator_export.collect_png(folder.parent, target, (189.921, 340.157))
            im = Image.new("RGB", (792, 1419), "white")
            im.save(source, dpi=(72, 72))
            with self.assertRaisesRegex(ValueError, "Unexpected Illustrator"):
                illustrator_export.collect_png(folder.parent, target, (189.921, 340.157))
            im.save(source, dpi=(300, 300))
            expected = source.read_bytes()
            illustrator_export.collect_png(folder.parent, target, (189.921, 340.157))
            self.assertEqual(target.read_bytes(), expected)

    def test_atlas_tile_preserves_pixels_at_one_pixel_difference(self):
        image = Image.new("RGB", (792, 1419), "white")
        image.putpixel((400, 900), (0, 0, 0))
        with atlas.atlas_tile(image, (792, 1418)) as tile:
            self.assertEqual(tile.tobytes(), image.crop((0, 0, 792, 1418)).tobytes())
        with atlas.atlas_tile(image, (906, 1638)) as tile:
            self.assertEqual(tile.size, (906, 1638))
        self.assertEqual(image.size, (792, 1419))

    def test_missing_fonts_stop_before_illustrator_export(self):
        with patch.object(illustrator_export, "check_fonts", return_value=False), \
                patch.object(illustrator_export, "run_export") as run:
            with self.assertRaisesRegex(RuntimeError, "Missing Illustrator fonts"):
                illustrator_export.export_pngs(Path("."), {}, {"sample.ai": {}}, Path("."))
            run.assert_not_called()

    def test_community_export(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            cards = root / "cards"
            dest = root / "community"
            for edition in card_png.COMMUNITY_FOLDERS:
                folder = cards / edition
                folder.mkdir(parents=True)
                Image.new("RGB", (2, 3)).save(folder / "карта.png")
                (folder / "report.json").write_text("{}")
            card_png.export_community(cards, dest)
            self.assertEqual(len(list(dest.rglob("*.png"))), 5)
            self.assertFalse(list(dest.rglob("*.json")))
            target = dest / "Войны" / "карта.png"
            self.assertEqual(target.read_bytes(), (cards / "WoME" / target.name).read_bytes())
            with self.assertRaises(FileExistsError):
                card_png.export_community(cards, dest)
            self.assertTrue(target.exists())

    def test_faction_export(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            cards = root / "cards"
            folder = cards / card_png.FACTION_DIR
            folder.mkdir(parents=True)
            name = "ТФ_03_Выводок_Шелоб_Верх.png"
            Image.new("RGB", (4, 3)).save(folder / name)
            card_png.export_community(cards, root / "all")
            card_png.export_community(cards, root / "only", factions_only=True)
            self.assertEqual((root / "all" / "Войны" / "Фракции" / name).read_bytes(),
                             (root / "only" / name).read_bytes())

    def test_tile_incremental(self):
        paths = [Path(f"ТФ_01_{title.replace(' ', '_')}_{side}.png")
                 for title in TILES for side in FIELDS]
        with self.assertRaises(ValueError):
            tile_sources(paths[:-1])
        with self.assertRaises(ValueError):
            tile_sources(paths + paths[:1])
        with TemporaryDirectory() as tmp:
            dest = Path(tmp)
            stage = dest / "stage"
            stage.mkdir()
            cache = atlas.AtlasCache(dest)
            for path in paths:
                Image.new("RGB", (112, 100), "white").save(dest / path)
                cache.entries[path.name] = dict(hash=atlas.digest(dest / path))
            profile = ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB")).tobytes()
            icc = dest / "System32/spool/drivers/color/sRGB Color Space Profile.icm"
            icc.parent.mkdir(parents=True)
            icc.write_bytes(profile)
            with patch.dict(os.environ, {"SystemRoot": tmp}):
                atlas.build_tiles(cache, stage, paths)
                self.assertEqual(len(list(stage.glob("*.jpg"))), 12)
                cache.publish(stage)
                atlas.build_tiles(cache, stage, paths)
                self.assertEqual(list(stage.glob("*.jpg")), [])
                front = Path("ТФ_01_Горцы_Дунланда_Верх.png")
                Image.new("RGB", (112, 100), "blue").save(stage / front)
                cache.entries[front.name]["hash"] = atlas.digest(stage / front)
                atlas.build_tiles(cache, stage, paths)
                expected = stage / "theHillmenOfDunland.ImageURL.jpg"
                self.assertEqual(list(stage.glob("*.jpg")), [expected])
                with Image.open(expected) as result:
                    self.assertTrue(result.info["progressive"])
                    self.assertEqual(result.info["icc_profile"], profile)
                    self.assertEqual(JpegImagePlugin.get_sampling(result), 0)

    def test_faction_pairs(self):
        with self.assertRaisesRegex(ValueError, "Incomplete"):
            list(card_png.faction_sides([]))
        folder = atlas.OUTPUT / "standard" / "cards" / card_png.FACTION_DIR
        if not folder.exists():
            self.skipTest("Run npm run atlases -- factionCards first")
        for code in ("СФ", "ТФ"):
            for number in range(1, 4):
                files = list(folder.glob(f"{code}_{number:02d}_*.png"))
                self.assertEqual(len(files), 2)
                self.assertEqual({f.stem.split("_")[-1] for f in files}, {"Верх", "Низ"})
                self.assertEqual(len({f.stem.rsplit("_", 1)[0] for f in files}), 1)
                for file in files:
                    with Image.open(file) as png:
                        self.assertIn(png.width, (1583, 1584))
                        self.assertIn(png.height, (1418, 1419))
                        png.verify()

    def test_card_paths(self):
        card = dict(file=atlas.card_corrections.BASE, page=27, title="Сила Тома Бомбадила")
        with patch.object(card_png, "battle_title", return_value="Выгодная позиция"):
            path = card_png.card_path("freeStrategy", card, "3/24\n3", None, 340)
            self.assertEqual(path.as_posix(), "cards/Base/СС_03_Сила_Тома_Бомбадила_Выгодная_позиция.png")
        with patch.object(card_png, "battle_title", return_value=""):
            with self.assertRaisesRegex(ValueError, "Missing combat"):
                card_png.card_path("freeStrategy", card, "3/24", None, 340)
        card.update(file=atlas.WOME, page=34, title="Древобород — Пастырь деревьев")
        for footer, suffix in [("WM 1/1", ""), ("PROMO 1", "_Промо")]:
            path = card_png.card_path("companions", card, footer, None, 340)
            self.assertEqual(path.name, f"СП_01_Древобород_Пастырь_деревьев{suffix}.png")
        self.assertEqual(card_png.prefix("companions", 1, "5"), "ТП")
        self.assertEqual(card_png.prefix("fateOfErebor", 4, "24"), "СГ")
        self.assertEqual(card_png.prefix("fateOfErebor", 8, "24"), "ТС")

    def test_unrecognized_artwork_is_not_patched(self):
        for number in atlas.card_corrections.CHECKS:
            with self.assertRaisesRegex(ValueError, "Artboard .* changed"):
                atlas.card_corrections.patch_stream(number, b"new layout")

    @unittest.skipUnless(os.getenv("WOTR_CHECK_FULL_EXPORT") == "1", "Requires both full atlas builds")
    def test_full_native_export(self):
        for edition, count in [("standard", 255), ("with-promos", 257)]:
            folder = atlas.OUTPUT / edition
            reports = list(folder.glob("*.json"))
            self.assertEqual(len(reports), 8, edition)
            with self.subTest(edition=edition):
                paths = set()
                for report in reports:
                    data = atlas.read(report)
                    cols, rows = data["grid"]
                    width, height = data["tile"]
                    with Image.open(report.with_suffix(".jpg")) as image:
                        self.assertEqual(image.size, (cols * width, rows * height))
                    for slot, card in data["slots"].items():
                        self.assertEqual(int(slot), 20 if card["id"] is None else card["id"] % 100)
                        paths.add(folder / card["png"])
                paths.update((folder / "cards" / card_png.FACTION_DIR).glob("*.png"))
                self.assertEqual(len(paths), count)
                for path in paths:
                    with Image.open(path) as image:
                        self.assertEqual(image.format, "PNG")
                        self.assertEqual(tuple(round(n) for n in image.info.get("dpi", ())), (300, 300), path)
                        image.verify()

    def test_base_card_proofs(self):
        folder = atlas.OUTPUT / "standard"
        if not (folder / "freeStrategy.json").exists():
            self.skipTest("Run npm run atlases -- all first")
        for group, slot, page, phrase in [
            ("freeStrategy", "2", 27, "или атаковать их."),
            ("freeCharacters", "21", 22, "или спутник участвует в битве."),
            ("shadowCharacters", "10", 83, "приносит хотя бы 1 попадание"),
        ]:
            card = atlas.read(folder / (group + ".json"))["slots"][slot]
            self.assertEqual(card["page"], page)
            proof = atlas.pdf.PdfDocument(folder / card["proof"])
            try:
                self.assertEqual(len(proof), 1)
                text = proof[0].get_textpage().get_text_bounded()
                self.assertIn(phrase, " ".join(text.split()))
            finally:
                proof.close()

    def test_current_ru_manifest(self):
        pages = atlas.read(Path(atlas.__file__).with_name("atlas_pages.json"))
        labels = atlas.card_labels("ru", lambda rel: atlas.read(atlas.ROOT / rel))
        cards, _ = atlas.catalog(atlas.read(atlas.ROOT / "dist/ru/WarOfTheRing.json"),
                              atlas.read(atlas.ROOT / "mod/locales/ru.json"), pages, labels)
        self.assertEqual(len(cards), 8)
        self.assertEqual(sum(len(a["cards"]) for a in cards.values()), 243)
        self.assertEqual(cards["companions"]["cards"][14]["page"], 34)
        self.assertEqual(cards["companions"]["cards"][30]["page"], 33)
        for key in atlas.PROMOS:
            self.assertEqual(set(cards[key]["cards"]), set(range(20)))


class CommunitySyncTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.drive = root / "Война Кольца Карты"
        self.drive.mkdir()
        self.cards = root / "cards"
        self.paths = [Path("Base/Карта.png"), Path("WoME/Фракции/Верх.png")]
        self.targets = [self.drive / sync.CURRENT / card_png.community_path(p) for p in self.paths]
        for path in self.paths:
            (self.cards / path).parent.mkdir(parents=True)
            Image.new("RGB", (4, 3), "red").save(self.cards / path)

    def publish(self, preview=False):
        sync.sync_community(self.cards, self.paths, self.drive, preview)

    def test_preview_partial_update_and_repeat(self):
        legacy = self.drive / "Для сравнения"
        legacy.mkdir()
        old = legacy / "Карта.png"
        old.write_bytes(b"old")
        self.publish(True)
        self.assertFalse((self.drive / sync.CURRENT).exists())
        self.publish()
        first, second = self.targets
        self.assertEqual(second.relative_to(self.drive), Path("Актуальные/Войны/Фракции/Верх.png"))
        untouched = first.stat().st_mtime_ns
        Image.new("RGB", (4, 3), "green").save(self.cards / self.paths[1])
        previous = second.read_bytes()
        self.publish(True)
        self.assertEqual(second.read_bytes(), previous)
        sync.sync_community(self.cards, self.paths[1:], self.drive)
        self.assertEqual(second.read_bytes(), (self.cards / self.paths[1]).read_bytes())
        with patch.object(sync, "install") as write:
            self.publish()
            write.assert_not_called()
        self.assertEqual(first.stat().st_mtime_ns, untouched)
        self.assertEqual(old.read_bytes(), b"old")

    def test_conflicts_before_writes_and_missing_drive(self):
        with self.assertRaises(FileNotFoundError):
            sync.sync_community(self.cards, self.paths, self.drive / "missing")
        with self.assertRaises(FileExistsError):
            sync.sync_community(self.cards, self.paths + [Path("Base/КАРТА.png")], self.drive)
        self.targets[1].mkdir(parents=True)
        with self.assertRaises(FileExistsError):
            self.publish()
        self.assertFalse(self.targets[0].exists())

    def test_retry_after_interrupted_copy(self):
        first, second = self.targets
        second.parent.mkdir(parents=True)
        second.write_bytes(b"previous")
        copy = sync.shutil.copyfile

        def interrupt(source, target):
            if source.name == second.name:
                target.write_bytes(b"incomplete")
                raise OSError("drive unavailable")
            return copy(source, target)

        with patch.object(sync.shutil, "copyfile", side_effect=interrupt), self.assertRaises(OSError):
            self.publish()
        self.assertTrue(first.exists())
        self.assertEqual(second.read_bytes(), b"previous")
        self.assertFalse(list(self.drive.rglob("*.tmp")))
        with patch.object(sync, "install", wraps=sync.install) as write:
            self.publish()
            self.assertEqual(write.call_count, 1)
        self.assertEqual(second.read_bytes(), (self.cards / self.paths[1]).read_bytes())

    def test_external_change_during_copy(self):
        source, target = self.cards / self.paths[0], self.targets[0]
        target.parent.mkdir(parents=True)
        target.write_bytes(b"other edit")
        with self.assertRaises(FileExistsError):
            sync.install(source, target, sync.digest(source), None)
        self.assertEqual(target.read_bytes(), b"other edit")
        self.assertFalse(list(self.drive.rglob("*.tmp")))


class IncrementalTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.dest = self.root / "output"
        self.dest.mkdir()
        self.file = "sample.ai"
        self.pages = {n: Path(f"cards/Base/{n}.png") for n in (1, 2)}
        self.atlases = {}
        for n, path in self.pages.items():
            name = f"deck{n}"
            Image.new("RGB", (112, 100), "blue").save(self.root / f"{name}.jpg")
            self.atlases[name] = dict(shape=[2, 1], url=name, cards={0: dict(png=path.as_posix())})
        self.edit("red")

    def edit(self, color):
        self.colors = {1: color, 2: "green"}
        images = [Image.new("RGB", (56, 100), c) for c in self.colors.values()]
        images[0].save(self.root / self.file, "PDF", save_all=True, append_images=images[1:])

    def export(self, source, docs, changed, stage):
        for number, path in changed[self.file].items():
            (stage / path).parent.mkdir(exist_ok=True, parents=True)
            Image.new("RGB", (56, 100), self.colors[number]).save(stage / path)

    def assemble(self, full=False, fail=False, community=None, other=None):
        with atlas.pdf.PdfDocument(self.root / self.file) as doc, TemporaryDirectory(dir=self.dest) as tmp, \
                patch.object(atlas, "export_pngs", side_effect=RuntimeError if fail else self.export) as export, \
                patch.object(atlas, "build", wraps=atlas.build) as build:
            atlas.assemble(atlas.AtlasCache(self.dest, full), self.root, {self.file: doc},
                           {self.file: self.pages}, self.atlases, self.root, Path(tmp), community, other=other)
            pages = list(export.call_args.args[2][self.file]) if export.called else []
            return pages, [call.args[0] for call in build.call_args_list]

    def snapshot(self):
        return {p: p.read_bytes() for p in self.dest.rglob("*") if p.is_file()}

    def test_one_card_and_full_equivalence(self):
        self.assertEqual(self.assemble(), ([1, 2], ["deck1", "deck2"]))
        times = {p: p.stat().st_mtime_ns for p in self.snapshot()}
        folder = self.root / "community"
        self.assertEqual(self.assemble(community=folder), ([], []))
        self.assertEqual(len(list(folder.rglob("*.png"))), 2)
        self.assertEqual(times, {p: p.stat().st_mtime_ns for p in self.snapshot()})
        self.edit("black")
        self.assertEqual(self.assemble(), ([1], ["deck1"]))
        result = self.snapshot()
        self.assertEqual(self.assemble(full=True), ([1, 2], ["deck1", "deck2"]))
        self.assertEqual(result, self.snapshot())

    def test_progressive_jpeg_preserves_template_srgb(self):
        profile = ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB")).tobytes()
        template = self.root / "deck1.jpg"
        image = Image.new("RGB", (112, 100), "blue")
        image.save(template, icc_profile=profile)
        reference = self.root / "quality90.jpg"
        image.save(reference, quality=90, subsampling=0)
        self.assemble()
        with Image.open(self.dest / "deck1.jpg") as result, Image.open(reference) as expected:
            self.assertTrue(result.info["progressive"])
            self.assertEqual(result.info["icc_profile"], profile)
            self.assertEqual(result.quantization, expected.quantization)
            self.assertEqual(JpegImagePlugin.get_sampling(result), 0)
        self.assertEqual(self.assemble(), ([], []))

    def test_damage_and_template_change(self):
        self.assemble()
        (self.dest / self.pages[2]).unlink()
        (self.dest / "deck1.jpg").write_bytes(b"broken")
        self.assertEqual(self.assemble(), ([2], ["deck1"]))
        Image.new("RGB", (112, 100), "white").save(self.root / "deck2.jpg")
        self.assertEqual(self.assemble(), ([], ["deck2"]))
        (self.dest / ".cache/build.json").write_text("{")
        self.assertEqual(self.assemble(), ([1, 2], ["deck1", "deck2"]))

    def test_failed_export_keeps_previous_build(self):
        self.assemble()
        before = self.snapshot()
        self.edit("black")
        with self.assertRaises(RuntimeError):
            self.assemble(fail=True)
        self.assertEqual(before, self.snapshot())
        self.assertEqual(self.assemble(), ([1], ["deck1"]))

    def test_other_edition_and_partial_rebuild(self):
        self.assemble()
        other = atlas.AtlasCache(self.dest)
        (self.dest / self.pages[1]).write_bytes(b"damaged")
        self.dest = self.root / "second"
        self.dest.mkdir()
        self.assertEqual(self.assemble(other=other), ([1], ["deck1", "deck2"]))
        deck = self.atlases.pop("deck1")
        path = self.pages.pop(1)
        self.atlases["deck2"]["cards"][0]["id"] = 100
        self.assertEqual(self.assemble(), ([], ["deck2"]))
        self.atlases["deck1"] = deck
        self.pages[1] = path
        self.assertEqual(self.assemble(), ([], []))
        self.assertEqual(self.assemble(full=True, other=other), ([2, 1], ["deck2", "deck1"]))

    def test_shared_profile_and_export_settings(self):
        self.assemble()
        self.edit("black")
        with patch("atlas_cache.profiles", return_value=["changed ICC"]):
            self.assertEqual(self.assemble()[0], [1, 2])
        script = self.root / "export.jsx"
        script.write_text("changed settings")
        with patch.object(illustrator_export, "SCRIPT", script):
            self.assertEqual(self.assemble()[0], [1, 2])


if __name__ == "__main__":
    unittest.main()
