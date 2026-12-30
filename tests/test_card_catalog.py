import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import card_catalog as cat
import card_review as review


class CatalogTests(unittest.TestCase):
    def test_catalog_matches_current_card_names(self):
        locales = review.ROOT / "mod/locales"
        cards = review.load(locales / "cards/catalog.json")["cards"]
        keys = set()
        for group in ("events", "cards"):
            for key, name in review.load(locales / group / "en.json"):
                if "/" not in key:
                    continue
                self.assertNotIn(key, keys)
                keys.add(key)
                self.assertEqual(cards[key]["enName"], name, key)
        self.assertEqual(keys, {key for key in cards if "/" in key})

    def setUp(self):
        self.index = {"images": {"key": {"source": "en.png", "box": [0, 0, 4, 4]}}, "missing": []}
        self.snapshot = {"cards": {"key": {"en": {"path": "en.png", "box": [0, 0, 4, 4]}}},
                         "tiles": {}, "promos": []}

    def test_missing(self):
        self.index["images"].clear()
        with self.assertRaises(ValueError):
            review.validate(self.index, self.snapshot, {})

    def test_duplicate(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / "input.json"
            path.write_text('{"key":1,"key":2}')
            with self.assertRaises(ValueError):
                review.load(path)

    def test_wrong_source_and_slot(self):
        for key, value in (("source", "other"), ("box", [1, 0, 5, 4])):
            with self.subTest(key=key):
                item = self.index["images"]["key"]
                original = item[key]
                item[key] = value
                with self.assertRaises(ValueError):
                    review.validate(self.index, self.snapshot, {})
                item[key] = original

    def test_only_changed_field_loses_approval(self):
        img = Image.new("RGB", (4, 4))
        for x in (0, 2):
            block = dict(field="effect", box=[x, 0, x+2, 4], paddle=[], tesseract=[])
            old = dict(text="**If** [icon] 2", approved=True, version=review.version(img, block))
            other = img.copy()
            other.putpixel((0, 0), (255, 0, 0))
            field = review.draft(other, block, "")
            review.merge(field, old)
            self.assertEqual(field["approved"], x == 2)
            self.assertEqual(field["edit"], old["text"])
            self.assertIn("missing", field["flags"])

    def test_roundtrip(self):
        with TemporaryDirectory() as temp:
            edits = Path(temp) / "review.json"
            entry = dict(version="v", text="Use 1 die", approved=True)
            review.save(edits, dict(snapshot="a", decisions={"key#effect": entry}))
            choices = review.decisions(None, edits, "a")
            self.assertEqual(choices["key#effect"], entry)
            with self.assertRaises(ValueError):
                review.decisions(None, edits, "b")

    def test_review_is_not_owner_approval(self):
        decision = dict(version="v", text="Add 1", approved=False, reviewedBy="Codex")
        for version in ("v", "changed"):
            field = dict(version=version, flags=[])
            review.merge(field, decision)
            self.assertFalse(field["approved"])
            self.assertEqual(field["edit"], "Add 1")
            self.assertEqual("reviewedBy" in field, version == "v")

    def test_single_combat(self):
        source = dict(file="Warriors of Middle-earth.ai", page=7, en=dict(path="en/atlas.freeStrategy.jpg"))
        kind = cat.layout("key", source)
        fields, _ = cat.segment(Image.new("RGB", (906, 1638)), kind, [])
        self.assertEqual([x["field"] for x in fields], ["combatTitle", "combatEffect"])

    def test_unread_title(self):
        block = dict(field="title", box=[0, 0, 8, 8], paddle=[],
                     tesseract=[dict(text="A title")])
        field = review.draft(Image.new("RGB", (8, 8)), block, "A title")
        self.assertTrue({"name", "missing", "disagree"} <= set(field["flags"]))

    def test_partial_or_duplicate_fields(self):
        for names in (["title"], ["title", "title"]):
            with self.assertRaises(ValueError):
                review.check_fields("faction", [dict(field=n) for n in names])

    def test_html_and_registry_roundtrip(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "catalog/raw").mkdir(parents=True)
            (root / "en").mkdir()
            image = Image.new("RGB", (4, 4))
            image.save(root / "en/card.png")
            index = dict(snapshot="a", missing=[], images={"key": dict(path="card.png", sha256="hash")})
            sources = {"key": dict(file="source.ai", page=2, en=dict(title="Title"))}
            line = dict(text="</script>", confidence=.94)
            fields = [dict(field=name, paddle=[line], tesseract=[line], box=[0, y, 4, y+2])
                      for name, y in (("title", 0), ("effect", 2))]
            raw = dict(key="key", sha256="hash", size=[4, 4], symbols=[], fields=fields)
            review.save(root / "catalog/raw/key.json", raw)
            registry = root / "registry.json"
            edit = dict(text="Approved", approved=True, version=review.version(image, fields[0]))
            review.publish(root, index, sources, {"key": "faction"}, {"key": {}},
                           {"key#title": edit}, registry)
            html = (root / "catalog/index.html").read_text(encoding="utf-8")
            self.assertEqual(html.count("</script>"), 1)
            self.assertNotIn("/*DATA*/", html)
            stored = review.decisions(registry, None, "a")
            self.assertEqual(stored["key#title"]["text"], "Approved")
            self.assertNotIn("key#effect", stored)
            self.assertEqual(review.load(root / "catalog/raw/key.json"), raw)


if __name__ == "__main__":
    unittest.main()
