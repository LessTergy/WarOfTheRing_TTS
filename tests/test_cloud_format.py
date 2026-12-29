# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Offline format checks on disposable TTS catalogs."""
import hashlib
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

import bson

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import check_cloud_format as catalog


class FormatTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.tree = {"0": "RU", "1": "RU\\Cards"}
        self.data = b"published"
        self.sha = hashlib.sha1(self.data).hexdigest().upper()
        self.name = self.sha + "_deck.jpg"
        self.item = dict(Name="deck.jpg", Folder="RU\\Cards", Date="12/29/2026",
                         URL=f"https://steamusercontent.com/ugc/123/{self.sha}/",
                         Size=len(self.data), Extra={"tags": [bson.Int64(5), b"abc", None]})
        (self.root / self.name).write_bytes(self.data)

    def run_audit(self):
        (self.root / "CloudFolder.bson").write_bytes(bson.encode(self.tree))
        (self.root / "CloudInfo.bson").write_bytes(bson.encode({self.name: self.item}))
        before = {path: path.read_bytes() for path in self.root.iterdir()}
        try:
            catalog.audit(self.root)
        finally:
            self.assertEqual(before, {path: path.read_bytes() for path in self.root.iterdir()})

    def test_unknown_fields_and_root(self):
        self.run_audit()
        self.item.update(Folder="", SourceSize=len(self.data), SourceHash=self.sha)
        self.run_audit()

    def test_non_roundtrippable_document(self):
        # A dict would silently discard the first occurrence of a repeated key.
        pair = bson.encode({"x": 1})[4:-1]
        raw = (5 + 2 * len(pair)).to_bytes(4, "little") + pair * 2 + b"\0"
        with self.assertRaisesRegex(ValueError, "lossy"):
            catalog.decode_exact(raw, "test")
        with self.assertRaises(bson.errors.InvalidBSON):
            catalog.decode_exact(raw[:-1], "test")

    def test_folder_structure(self):
        for self.tree in ({"1": "RU"}, {"0": "RU/Cards"}, {"0": "RU", "1": "ru"},
                          {"0": "RU", "1": "RU/../Cards"}, {"0": "RU"}):
            with self.subTest(tree=self.tree), self.assertRaises(ValueError):
                self.run_audit()

    def test_unsupported_record(self):
        original = self.item
        for change in (dict(Size=True), dict(Size=1), dict(Name="wrong"), dict(Folder=None),
                       dict(Date=123), dict(URL="unknown"), dict(SourceHash=self.sha),
                       dict(SourceSize=9), dict(SourceHash="X"*40, SourceSize=9),
                       dict(SourceHash="0"*40, SourceSize=9)):
            self.item = original | change
            with self.subTest(change=change), self.assertRaises(ValueError):
                self.run_audit()

    def test_same_size_corruption(self):
        (self.root / self.name).write_bytes(self.data[::-1])
        with self.assertRaisesRegex(ValueError, "UGC URL"):
            self.run_audit()

    def test_source_requires_both_size_and_hash(self):
        header = b"\x89PNG\r\n\x1a\n"
        end = b"\0\0\0\0IEND\xaeB\x60\x82"
        source = header + end
        published = header + b"\0\0\0\x03iTXtabc1234" + end
        fields = dict(SourceHash=hashlib.sha1(source).hexdigest(), SourceSize=len(source))
        self.assertEqual(catalog.check_source(published, fields), "PNG without one iTXt")
        for change in (dict(SourceSize=1), dict(SourceHash="0"*40)):
            with self.assertRaises(ValueError):
                catalog.check_source(published, fields | change)
        with self.assertRaises(ValueError):
            catalog.check_source(published.replace(b"iTXt", b"IDAT"), fields)


if __name__ == "__main__":
    unittest.main()
