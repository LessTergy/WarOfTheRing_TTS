"""Bind OCR drafts to the bilingual snapshot. Never publish unreviewed OCR."""
import hashlib
import json
import re
from contextlib import ExitStack, closing
from pathlib import Path

import pypdfium2 as pdf
from PIL import Image

from benchmark_ocr import normalize, save
from card_png import battle_title
from card_reference import ORDER, ROOT


def unique(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"Duplicate key: {key}")
        result[key] = value
    return result


def load(path):
    return json.loads(path.read_bytes(), object_pairs_hook=unique)


def validate(index, snapshot, fixture):
    sources = unique([*snapshot["cards"].items(), *snapshot["tiles"].items()])
    images = index["images"]
    if images.keys() != sources.keys() or index["missing"] != snapshot["promos"]:
        raise ValueError("Missing or unexpected source")
    for key, image in images.items():
        en = sources[key]["en"]
        if isinstance(en, dict):
            if image["box"] != en["box"]:
                raise ValueError(f"Wrong card slot: {key}")
            en = en["path"]
        if image["source"] != en or (key in fixture and fixture[key]["sha256"] != image["sha256"]):
            raise ValueError(f"Wrong image: {key}")
    return sources


def russian(snapshot, folder, sources, layouts):
    titles = {}
    docs = {}
    with ExitStack() as stack:
        for key, source in sources.items():
            kind = layouts[key]
            if kind in ("event", "front", "back"):
                path = "ai/" + source["file"]
                if path not in docs:
                    file = folder / path
                    with file.open("rb") as stream:
                        if hashlib.file_digest(stream, "sha256").hexdigest() != snapshot["files"][path]["sha256"]:
                            raise ValueError(f"Changed PDF layer: {path}")
                    docs[path] = stack.enter_context(closing(pdf.PdfDocument(file)))
                with closing(docs[path][source["page"] - 1]) as page, closing(page.get_textpage()) as text:
                    h = page.get_height()
                    if kind == "event":
                        combat = battle_title(text, h)
                        if not re.search("[А-Яа-яЁё]", combat):
                            raise ValueError(f"Missing RU combat title: {key}")
                        titles[key] = dict(title=source["ru"]["title"], combatTitle=combat)
                    else:
                        titles[key] = dict(title=" ".join(text.get_text_bounded(bottom=h*.83).split()))
            elif kind == "battle":
                titles[key] = dict(combatTitle=source["ru"]["title"])
            else:
                titles[key] = dict(title=source["ru"]["title"])
    return titles


def version(img, block):
    crop = img.crop(block["box"]).convert("RGB")
    digest = hashlib.sha256(crop.tobytes())
    for name in ("field", "box", "paddle", "tesseract", "text"):
        digest.update(json.dumps(block.get(name), sort_keys=True).encode())
    return digest.hexdigest()


def decisions(registry, edits, snapshot):
    result = {}
    if registry and registry.exists():
        existing = load(registry)
        if existing["schema"] != 1:
            raise ValueError("Unsupported registry")
        for key, card in existing["cards"].items():
            for entry in card["fields"]:
                if "text" in entry:
                    result[key + "#" + entry["field"]] = dict(entry, approved=True)
                elif "draft" in entry:
                    result[key + "#" + entry["field"]] = dict(entry, text=entry["draft"], approved=False)
    if edits:
        data = load(edits)
        if data["snapshot"] != snapshot:
            raise ValueError("Wrong review snapshot")
        result.update(data["decisions"])
    return result


def merge(field, old):
    if old is None:
        return
    if (not isinstance(old.get("text"), str) or not isinstance(old.get("approved"), bool)
            or not isinstance(old.get("version"), str) or (old["approved"] and not old["text"].strip())):
        raise ValueError("Empty decision")
    field["edit"] = old["text"]
    field["approved"] = old["version"] == field["version"] and old["approved"] is True
    if old["version"] == field["version"] and old.get("reviewedBy") == "Codex" and not field["approved"]:
        field["reviewedBy"] = "Codex"
    if old["version"] != field["version"]:
        field["flags"].append("changed")


def draft(img, block, name):
    engines = {e: "\n".join(line["text"] for line in block[e]) for e in ("paddle", "tesseract")}
    a, b = map(normalize, engines.values())
    flags = []
    if not a or not b:
        flags.append("missing")
    if a != b:
        flags.append("disagree")
    if re.findall(r"\d+", a) != re.findall(r"\d+", b):
        flags.append("digits")
    if name and normalize(name) != a:
        flags.append("name")
    if any(line["confidence"] < .90 for line in block["paddle"]):
        flags.append("low")
    if block["field"] == "condition" or re.search(r"\b(play|use|only|if|when)\b", a):
        flags.append("condition")
    return dict(field=block["field"], box=block["box"], version=version(img, block),
                reference=block.get("text"), expectedName=name, flags=flags, **engines)


def check_fields(kind, blocks):
    names = [b["field"] for b in blocks]
    if kind == "character":
        if names[:2] == ["title", "subtitle"] and len(names) >= 3 and len(set(names)) == len(names):
            return
    elif names == ORDER[kind]:
        return
    raise ValueError(f"Missing, duplicate or unordered fields for {kind}: {names}")


def publish(work, index, sources, layouts, titles, decisions, registry):
    out = work / "catalog"
    # Card artwork is pinned, but the live TTS label can be corrected after capture.
    labels = unique(pair for group in ("events", "cards")
                    for pair in load(ROOT / "mod/locales" / group / "en.json") if "/" in pair[0])
    rows, bindings = [], {}
    remaining = set(decisions)
    for key, source in sources.items():
        image = index["images"][key]
        raw = load(out / "raw" / (key.replace("/", "_") + ".json"))
        if raw["key"] != key or raw["sha256"] != image["sha256"]:
            raise ValueError(f"Stale OCR: {key}")
        kind = layouts[key]
        check_fields(kind, raw["fields"])
        name = labels.get(key, source["en"]["title"]) if isinstance(source["en"], dict) else ""
        binding = dict(sha256=image["sha256"], file=source["file"], page=source["page"],
                       layout=kind, enName=name, ru=titles[key], fields=[])
        fields = []
        with Image.open(work / "en" / image["path"]) as img:
            for i, block in enumerate(raw["fields"]):
                expected = name if not i else ""
                if kind == "character":
                    parts = re.split(r": | \(", name.rstrip(")"), maxsplit=1)
                    expected = parts[i] if i < len(parts) else ""
                field = draft(img, block, expected)
                ident = key + "#" + field["field"]
                remaining.discard(ident)
                merge(field, decisions.get(ident))
                entry = dict(field=field["field"], version=field["version"])
                if field.get("approved"):
                    entry["text"] = field["edit"]
                elif "edit" in field:
                    entry["draft"] = field["edit"]
                    if "reviewedBy" in field:
                        entry["reviewedBy"] = field["reviewedBy"]
                binding["fields"].append(entry)
                fields.append(field)
        bindings[key] = binding
        rows.append(dict(binding, fields=fields, key=key, path=image["path"],
                         size=raw["size"], symbols=raw["symbols"]))
    if remaining:
        raise ValueError(f"Unknown decisions: {sorted(remaining)}")
    data = dict(snapshot=index["snapshot"], cards=rows, missing=index["missing"])
    save(out / "catalog.json", data)
    template = Path(__file__).with_name("card_review.html").read_text(encoding="utf-8")
    page = template.replace("/*DATA*/", json.dumps(data, ensure_ascii=False).replace("<", "\\u003c"))
    (out / "index.html").write_text(page, encoding="utf-8")
    if registry:
        save(registry, dict(schema=1, snapshot=index["snapshot"], cards=bindings, missing=index["missing"]))
    print(len(rows), "images,", sum(len(row["fields"]) for row in rows), "fields")
