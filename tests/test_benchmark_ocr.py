import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import benchmark_ocr as bench


def result(raw):
    row = dict(text="Subtract 1\nfrom all dice.", field="effect", seconds=0)
    return bench.score(row, [dict(text=raw, confidence=0.99)] if raw else [])


class BenchmarkTests(unittest.TestCase):
    def test_empty_even_when_both_engines_agree(self):
        empty = result("")
        self.assertEqual(bench.metrics([empty])["missing"], 1)
        self.assertIn("missing", bench.review_flags(empty, empty))

    def test_typography_and_line_wrap(self):
        self.assertEqual(bench.normalize('“King’s” re-\nroll free‑folk'), '"king\'s" reroll free-folk')
        self.assertNotEqual(bench.normalize("free-folk"), "freefolk")

    def test_number_and_missing_line(self):
        full = result("Subtract 1 from all dice.")
        self.assertEqual(full["edits"], 0)
        self.assertEqual(result("Subtract I from all dice.")["edits"], 1)
        partial = result("Subtract 1")
        self.assertIn("mismatch", partial["flags"])
        self.assertIn("disagree", bench.review_flags(full, partial))

    def test_repeat(self):
        first = result("Subtract 1")
        self.assertEqual(first, result("Subtract 1"))
        self.assertEqual(first["raw"], "Subtract 1")
        self.assertEqual(bench.metrics([first])["wrong"], 1)

    def test_changed_model(self):
        with TemporaryDirectory() as temp, patch.object(bench, "MODELS", {"eng": bench.hashlib.sha256(b"a").hexdigest()}):
            root = Path(temp)
            (root / "eng").write_bytes(b"a")
            bench.verify_models(root)
            (root / "eng").write_bytes(b"b")
            with self.assertRaises(ValueError):
                bench.verify_models(root)

    def test_offline(self):
        with self.assertRaises(RuntimeError):
            bench.offline("socket.connect", ())


if __name__ == "__main__":
    unittest.main()
