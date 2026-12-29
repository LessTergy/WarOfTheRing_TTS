# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Cloud usage regression tests without Steam, TTS or access to a real register."""
import hashlib
import json
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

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

    def test_pending_publication_is_not_legacy(self):
        rows = self.scan()["indexed"]
        row = next(r for r in rows if not r["usedBy"])
        receipt = dict(status="verified", oldUrl="original", storage=row["file"],
                       url=row["oldUrl"], sha256=row["sha256"])
        usage.protect_pending(rows, receipt, "other")
        self.assertTrue(usage.candidate(row))
        usage.protect_pending(rows, receipt, "original")
        self.assertFalse(usage.candidate(row))
        self.assertEqual(len(usage.merge([], rows)), 1)

    def test_superseded_trial_and_pending_batch(self):
        rows = self.scan()["indexed"]
        trial, new = [r for r in rows if not r["usedBy"]]
        directory = self.remote / "receipts"
        account = directory / "steam/account"
        account.mkdir(parents=True)
        for path, row in [(directory / "erebor-steam.json", trial), (account / (new["sha256"] + ".json"), new)]:
            path.write_text(json.dumps(dict(key="atlas.fateOfErebor", status="verified", oldUrl="original",
                                            url=row["oldUrl"], storage=row["file"], sha256=row["sha256"])))
        legacy = [dict(oldUrl=trial["oldUrl"], newUrl=new["oldUrl"])]
        usage.protect_publications(rows, directory, "account", {"atlas.fateOfErebor": "original"}, legacy)
        self.assertTrue(usage.candidate(trial))
        self.assertFalse(usage.candidate(new))
        self.assertEqual(usage.merge(legacy, rows), legacy)

    def test_incomplete_inventory(self):
        del self.sizes[b"other"]
        with self.assertRaisesRegex(ValueError, "differ"):
            self.scan()

    def test_history_does_not_authorize_legacy(self):
        digest = hashlib.sha1(b"active").hexdigest().upper().encode()
        git = [b"/ugc/42/" + digest, b"\\/ugc\\/43\\/" + digest, b"/ugc/44/" + digest + b"0"]
        workshop = bson.encode({"ObjectStates": [{"url": "/ugc/42/" + digest.decode()}]})
        for name, data in [("WorkshopUpload", workshop), ("duplicate", b"active")]:
            (self.remote / name).write_bytes(data)
            self.sizes[name.encode()] = len(data)
        with patch.object(usage, "git_objects", return_value=git):
            report = usage.scan(self.remote, {}, self.sizes, self.meta, history=True)
        extras = {r["file"]: r for r in report["withoutUrl"]}
        self.assertEqual(extras["other"]["gitHandles"], ["42", "43"])
        self.assertEqual(extras["other"]["workshopUploadHandles"], ["42"])
        self.assertEqual(extras["other"]["sameBytesAs"], ["duplicate"])
        self.assertEqual(extras["WorkshopUpload"]["gitHandles"], [])
        self.assertEqual(len(usage.merge([], report["indexed"])), len(self.items))
        self.assertTrue(all("oldUrl" not in row for row in extras.values()))

    def test_unknown_workshop_format(self):
        data = bson.encode({"Unexpected": True})
        (self.remote / "WorkshopUpload").write_bytes(data)
        self.sizes[b"WorkshopUpload"] = len(data)
        with self.assertRaisesRegex(ValueError, "WorkshopUpload"):
            usage.scan(self.remote, {}, self.sizes, self.meta, history=True)

    def test_changed_metadata(self):
        self.meta["CloudInfo.bson"] = "changed"
        with self.assertRaisesRegex(ValueError, "differ"):
            self.scan()


if __name__ == "__main__":
    unittest.main()
