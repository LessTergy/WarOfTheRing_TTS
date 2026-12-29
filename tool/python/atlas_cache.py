"""Local, per-edition fingerprints for the Illustrator card builder."""
import hashlib
import json
from contextlib import closing
from pathlib import Path

from pypdf import PdfReader

from illustrator_checks import render


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def signature(*values):
    return hashlib.sha256(json.dumps(values, sort_keys=True).encode()).hexdigest()


def profiles(path):
    # PDFium can render distinct ICC profiles identically. Include the actual
    # profile data, independent of Illustrator's PDF object renumbering.
    result = set()
    with path.open("rb") as stream:
        for page in PdfReader(stream).pages:
            colors = page["/Resources"].get("/ColorSpace", {})
            for entry in colors.values():
                space = entry.get_object()
                if isinstance(space, list) and space[0] == "/ICCBased":
                    result.add(hashlib.sha256(space[1].get_object().get_data()).hexdigest())
    return sorted(result)


def fingerprint(doc, number, icc):
    # Render only for change detection. This includes shared artwork, font
    # resources and masks without relying on unstable PDF object numbers.
    with closing(doc[number - 1]) as page, render(page) as image:
        return signature(icc, page.get_size(), page.get_rotation(),
                         hashlib.sha256(image.tobytes()).hexdigest())


class AtlasCache:
    def __init__(self, dest, full=False):
        self.dest = dest
        self.path = dest / ".cache" / "build.json"
        self.full = full
        try:
            data = json.loads(self.path.read_text(encoding="utf8"))
        except (FileNotFoundError, ValueError):
            data = {}
        self.entries = data if isinstance(data, dict) else {}

    def lookup(self, path):
        entry = self.entries.get(path.as_posix())
        return entry if not self.full and isinstance(entry, dict) else {}

    def matches(self, path, key):
        entry = self.lookup(path)
        return (entry.get("key") == key and (self.dest / path).is_file()
                and digest(self.dest / path) == entry.get("hash"))

    def changed_pages(self, source, docs, targets, recipe):
        changed = {}
        for file, pages in targets.items():
            path = source / file
            original = digest(path)
            icc = None
            for number, png in pages.items():
                old = self.lookup(png)
                identity = signature(original, file, number, recipe)
                if old.get("source") == identity and old.get("key"):
                    key = old["key"]
                else:
                    if icc is None:
                        icc = profiles(path)
                    key = signature(file, number, recipe, fingerprint(docs[file], number, icc))
                if not self.matches(png, key):
                    changed.setdefault(file, {})[number] = png
                self.entries[png.as_posix()] = dict(source=identity, key=key, hash=old.get("hash"))
        return changed

    def publish(self, stage):
        # A failed export never advances the manifest. After an interrupted
        # replacement the old hashes force verification on the next run.
        for file in stage.rglob("*"):
            if file.is_file():
                path = file.relative_to(stage)
                target = self.dest / path
                checksum = digest(file)
                if path.as_posix() in self.entries:
                    self.entries[path.as_posix()]["hash"] = checksum
                if not target.is_file() or digest(target) != checksum:
                    target.parent.mkdir(parents=True, exist_ok=True)
                    file.replace(target)
        data = json.dumps(self.entries, ensure_ascii=False, sort_keys=True, indent=2)
        if not self.path.exists() or self.path.read_bytes() != data.encode():
            self.path.parent.mkdir(exist_ok=True)
            temp = stage / "manifest.tmp"
            temp.write_bytes(data.encode())
            temp.replace(self.path)
