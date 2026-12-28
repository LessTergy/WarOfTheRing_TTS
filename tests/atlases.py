"""Run with the same Python environment as tool/python/build_atlases.py."""
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import build_atlases as atlas
import card_png
from PIL import Image


class AtlasTests(unittest.TestCase):
    def setUp(self):
        self.profile = [["atlas.sample", "template"]]
        self.pages = {"sample.ai": [701, 700]}
        self.save = {
            "CustomDeck": {"7": {"FaceURL": "template", "NumWidth": 2, "NumHeight": 2}},
            "ContainedObjects": [
                {"CardID": 700, "Nickname": "Second"},
                {"CardID": 701, "Nickname": "First"},
            ],
        }

    def catalog(self):
        return atlas.catalog(self.save, self.profile, self.pages)["sample"]

    def test_bad_slots(self):
        for invalid in [700, 703, 704]:
            with self.subTest(card_id=invalid), self.assertRaises(ValueError):
                self.save["ContainedObjects"][1]["CardID"] = invalid
                self.pages["sample.ai"][0] = invalid
                self.catalog()

    def test_wrong_edition(self):
        self.profile[0][1] = "different"
        with self.assertRaisesRegex(ValueError, "unknown atlas"):
            self.catalog()

    def test_layout_and_hidden_face(self):
        def tile(doc, card, size, name):
            return Image.new("RGB", size, "red" if card["page"] == 1 else "green"), Path(
                "cards", "Base", f"{card['page']}.png")

        with TemporaryDirectory() as tmp, patch.object(atlas, "render", tile):
            folder = Path(tmp)
            out = folder / "output"
            out.mkdir()
            Image.new("RGB", (112, 200), "blue").save(folder / "sample.jpg")
            atlas.build("sample", self.catalog(), {"sample.ai": None}, folder, out, False)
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
                        self.assertEqual(png.size, (1583, 1418))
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
        cards = atlas.catalog(atlas.read(atlas.ROOT / "dist/ru/WarOfTheRing.json"),
                              atlas.read(atlas.ROOT / "mod/locales/ru.json"), pages)
        self.assertEqual(len(cards), 8)
        self.assertEqual(sum(len(a["cards"]) for a in cards.values()), 243)
        self.assertEqual(cards["companions"]["cards"][14]["page"], 34)
        self.assertEqual(cards["companions"]["cards"][30]["page"], 33)
        for key in atlas.PROMOS:
            self.assertEqual(set(cards[key]["cards"]), set(range(20)))


if __name__ == "__main__":
    unittest.main()
