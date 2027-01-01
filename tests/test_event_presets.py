# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow==13.0.0", "opencv-python-headless==5.1.0.95", "numpy==2.5.5"]
# ///
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import event_presets as presets
from event_match import divider, layout, rank, score


def text(role, *lines):
    return dict(role=role, lines=list(lines))


class EventTests(unittest.TestCase):
    def setUp(self):
        self.card = dict(blocks=[text("title", "An", "Event", "Card"), text("upper", "First"),
                                 text("upper", "Last"), text("battleTitle", "Battle"),
                                 text("battleCondition", "Play if"), text("battle", "Test")])

    def test_allowed_only(self):
        items = list(presets.candidates({"1": self.card}))
        ids = [b["id"] for b in items]
        self.assertNotIn("1-1-last", ids)
        self.assertIn("1-2-last", ids)
        self.assertNotIn("1-4-last", ids)
        self.assertEqual(len(ids), len(set(ids)))
        self.assertEqual([x["word"] for x in items if x["id"].startswith("1-5-")][:3], [105,105,100])
        self.assertEqual(set(presets.PRESETS), set().union(*presets.OPTIONS.values()))

    def test_background_divider_not_dark_text(self):
        image = np.full((1418,792), 180, np.uint8)
        image[807,180:675] = 90
        image[860,200:505] = 0
        self.assertEqual(divider(image), 807)
        with self.assertRaises(ValueError):
            divider(np.zeros_like(image))

    def test_overflow_is_not_an_automatic_choice(self):
        with patch("event_match.reference", return_value=np.zeros((1418,792),np.uint8)), \
                patch("event_match.divider", return_value=807):
            from collections import defaultdict
            result = rank({"1": self.card}, defaultdict(list), Path("."))["1"]
        grid = layout(self.card, result, 807)
        self.assertTrue(grid["frames"][1]["unresolved"])
        self.assertEqual(len(grid["warnings"]), 4)

    def test_shield_indent(self):
        rng = np.random.default_rng(42)
        pattern = rng.integers(0, 256, (25, 300), dtype=np.uint8)
        ink = np.zeros((1418,792), np.uint8)
        ink[750:775,187:487] = pattern
        match = score(ink, [(0,0,pattern)], False, 748, 807, 8)
        self.assertEqual(match["indents"], [16.8])
        self.assertEqual(match["y"], 180)

    def test_grid(self):
        page = dict(blocks=[dict(index=i, options=[dict(preset=p, score=1, weakest=1, y=79, indents=[0])])
                            for i,p in [(1,"standard"), (2,"standard"), (4,"condition"), (5,"combat")]])
        frames = layout(self.card, page, 863)["frames"]
        self.assertEqual(frames[1]["y"], 79.44)
        self.assertEqual(frames[2]["y"], 92.34)
        self.assertEqual(frames[4]["y"], 227.705)
        self.assertEqual(frames[5]["x"]+frames[5]["width"], 161.28)

    def test_incomplete_render_does_not_replace_manifest(self):
        with TemporaryDirectory() as temp:
            path = Path(temp)
            presets.write(path/"input.json", {"1": self.card})
            manifest = path/"sheets.json"
            manifest.write_text("before")
            with patch.object(presets, "invoke", side_effect=RuntimeError), self.assertRaises(RuntimeError):
                presets.render(path)
            self.assertEqual(manifest.read_text(), "before")


if __name__ == "__main__":
    unittest.main()
