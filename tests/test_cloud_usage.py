# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Cloud usage regression tests without Steam, TTS or access to a real register."""
import hashlib
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

import bson

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import cloud_usage as usage


class UsageTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.remote = Path(temp.name)
        self.items = {}
        for handle, data in [(11111, b"active"), (22222, b"unused"), (33333, b"unused")]:
            digest = hashlib.sha1(data).hexdigest().upper()
            name = "model.obj" if handle != 33333 else "copy.obj"
            key = digest + "_" + name
            (self.remote / key).write_bytes(data)
            self.items[key] = dict(Name=name, Date="today", Folder="Legacy", Size=len(data),
                                   URL=f"https://steamusercontent.com/ugc/{handle}/{digest}/")
        (self.remote / "CloudFolder.bson").write_bytes(bson.encode({"0": "Legacy"}))
        (self.remote / "CloudInfo.bson").write_bytes(bson.encode(self.items))
        (self.remote / "other").write_bytes(b"active")
        self.sizes = {p.name.encode(): p.stat().st_size for p in self.remote.iterdir()}
        self.meta = {p.name: usage.file_hash(p) for p in self.remote.glob("*.bson")}
        self.texts = {"en": "https://other-host/ugc/11111/" + hashlib.sha1(b"active").hexdigest(),
                      "ru": hashlib.sha1(b"unused").hexdigest(), "source": ""}

    def scan(self):
        return usage.scan(self.remote, self.texts, self.sizes, self.meta)

    def test_handles_and_unindexed_content(self):
        report = self.scan()
        self.assertEqual(report["withoutUrl"][0]["sameContentIn"], ["en"])
        entries = usage.merge([], report["indexed"])
        self.assertEqual(len(entries), 2)
        self.assertTrue(all(e["sameContentIn"] == ["ru"] for e in entries))
        self.assertEqual(len({e["sha256"] for e in entries}), 1)
        self.assertFalse(any("11111" in e["oldUrl"] for e in entries))

    def test_repeat_and_reactivation(self):
        old = dict(oldUrl="https://example.org/other", newUrl="replacement")
        entries = usage.merge([old], self.scan()["indexed"])
        self.assertEqual(usage.merge(entries, self.scan()["indexed"]), entries)
        self.texts.update(ru="/ugc/22222/", source="/ugc/33333/")
        self.assertEqual(usage.merge(entries, self.scan()["indexed"]), [old])

    def test_incomplete_inventory(self):
        del self.sizes[b"other"]
        with self.assertRaisesRegex(ValueError, "differ"):
            self.scan()

    def test_changed_metadata(self):
        self.meta["CloudInfo.bson"] = "changed"
        with self.assertRaisesRegex(ValueError, "differ"):
            self.scan()


if __name__ == "__main__":
    unittest.main()
