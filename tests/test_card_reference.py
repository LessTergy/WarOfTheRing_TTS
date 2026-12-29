# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow==13.0.0"]
# ///
import json
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import card_reference as ref


class ReferenceTests(unittest.TestCase):
    def test_control_set(self):
        rows = ref.read(ref.FIXTURE)
        ref.validate_groups(rows)
        self.assertEqual({row["layout"] for row in rows}, set(ref.ORDER))
        for split, count in (("dev", 35), ("test", 38)):
            part = [r for r in rows if r["split"] == split]
            self.assertEqual(sum(len(r["blocks"]) for r in part), count)
            self.assertTrue(set(ref.ORDER) - {"special"} <= {r["layout"] for r in part})
        for row in rows:
            ref.validate(row, (2048, 1832))

    def test_unordered_or_overlapping_columns(self):
        back = next(r for r in ref.read(ref.FIXTURE) if r["layout"] == "back")
        blocks = back["blocks"]
        with self.assertRaises(ValueError):
            ref.validate(back | dict(blocks=blocks[::-1]), (2048, 1832))
        blocks[-1]["box"][0] = blocks[1]["box"][2] - 1
        with self.assertRaises(ValueError):
            ref.validate(back, (2048, 1832))

    def test_sides_stay_together(self):
        rows = [dict(key="tile.ImageURL", split="dev"), dict(key="tile.ImageSecondaryURL", split="test")]
        with self.assertRaises(ValueError):
            ref.validate_groups(rows)

    def test_exclude_only_intersecting_symbols(self):
        boxes = [[0, 0, 21, 12], [30, 10, 40, 20], [28, 15, 50, 30]]
        self.assertEqual(list(ref.exclusions([20, 10, 30, 20], boxes)), [[0, 0, 1, 2], [8, 5, 10, 10]])

    def test_crop_and_neighbor_boundary(self):
        with TemporaryDirectory() as tmp:
            work = Path(tmp) / "en"
            work.mkdir()
            source = work / "card.png"
            image = Image.new("RGB", (100, 100), "red")
            image.paste("white", (10, 10, 90, 90))
            image.save(source)
            sha = ref.hashlib.sha256(source.read_bytes()).hexdigest()
            blocks = [dict(field="title", box=[10, 10, 90, 30], text="A"),
                      dict(field="effect", box=[10, 30, 90, 90], text="B")]
            row = dict(key="card", layout="faction", split="dev", sha256=sha, symbols=[], blocks=blocks)
            manifest = dict(images={"card": dict(sha256=sha, path=source.name)})
            (work / "index.json").write_text(json.dumps(manifest))
            fixture = work / "fixture.json"
            fixture.write_text(json.dumps([row]))
            with patch.object(ref, "FIXTURE", fixture):
                ref.export(work)
                with Image.open(work.parent / "reference/dev/card_effect.png") as crop:
                    self.assertEqual(crop.size, (80, 60))
                    self.assertEqual(crop.getcolors(), [(4800, (255, 255, 255))])
                source.write_bytes(b"changed")
                with self.assertRaisesRegex(ValueError, "Changed reference"):
                    ref.export(work)
            blocks[1]["box"][3] = 101
            with self.assertRaisesRegex(ValueError, "Outside"):
                ref.validate(row, image.size)


if __name__ == "__main__":
    unittest.main()
