# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow==13.0.0"]
# ///
"""Validate English reference regions and export isolated OCR evaluation data."""
import argparse
import hashlib
import json
from html import escape
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
FIXTURE = ROOT / "tests/fixtures/card_ocr_en.json"
ORDER = {
    "event": ["title", "effect", "combatTitle", "combatEffect"],
    "battle": ["combatTitle", "combatEffect"],
    "faction": ["title", "effect"],
    "special": ["title", "effect"],
    "character": ["title", "subtitle", "condition", "guide", "ability1", "ability2", "note"],
    "front": ["title", "condition"],
    "back": ["title", "left", "right"],
}


def read(path):
    return json.loads(path.read_text(encoding="utf8"))


def validate(row, size):
    blocks = row["blocks"]
    fields = [b["field"] for b in blocks]
    layout = row["layout"]
    order = ORDER[layout]
    if layout == "character":
        order = [f for f in order if f in fields or f in ("title", "subtitle", "ability1")]
    if fields != order or any(not b["text"].strip() for b in blocks):
        raise ValueError(f"Missing or unordered fields: {row['key']}")
    width, height = size
    for x, y, right, bottom in [b["box"] for b in blocks] + row["symbols"]:
        if not (0 <= x < right <= width and 0 <= y < bottom <= height):
            raise ValueError(f"Outside image: {row['key']}")
    for prev, cur in zip(blocks, blocks[1:]):
        if cur["field"] == "right":
            valid = prev["box"][2] <= cur["box"][0] and cur["box"][1] >= blocks[0]["box"][3]
        else:
            valid = prev["box"][3] <= cur["box"][1]
        if not valid:
            raise ValueError(f"Overlapping or reversed blocks: {row['key']}")


def validate_groups(rows):
    groups = {}
    seen = set()
    for row in rows:
        key, split = row["key"], row["split"]
        group = key.split(".")[0]
        if split not in ("dev", "test") or key in seen or groups.setdefault(group, split) != split:
            raise ValueError(f"Duplicate or mixed reference: {key}")
        seen.add(key)


def exclusions(box, symbols):
    """Translate symbol intersections to the coordinate system of the cropped block."""
    x, y, right, bottom = box
    for left, top, r, b in symbols:
        if max(x, left) < min(right, r) and max(y, top) < min(bottom, b):
            yield [max(x, left) - x, max(y, top) - y, min(right, r) - x, min(bottom, b) - y]


def export(work):
    rows = read(FIXTURE)
    validate_groups(rows)
    images = read(work / "index.json")["images"]
    out = work.parent / "reference"
    parts = ['''<!doctype html><html lang="ru"><meta charset="utf-8">
<title>Сверка английских карт</title>
<style>body{margin:2rem auto;max-width:1180px;background:#f6f4ee;color:#192f31;font:17px/1.5 system-ui}
article{background:white;padding:1rem;margin:1rem 0}section{display:grid;grid-template-columns:1fr 1fr;
gap:1rem;border-top:1px solid #ddd;padding:1rem 0}img{max-width:100%}p{white-space:pre-line;margin:0}
a{color:#17696a}select{font:inherit;padding:.3rem}h2{font-size:1.15rem}</style>
<h1>Сверка английских карт</h1>
<label>Выборка <select onchange="for(const a of document.querySelectorAll('article')) a.hidden=this.value && a.className!==this.value">
<option value="">Все</option><option value="dev">Настройка</option><option value="test">Контроль</option>
</select></label> · Нажмите на заголовок для просмотра карты или на фрагмент для увеличения.''']
    for split in ("dev", "test"):
        folder = out / split
        folder.mkdir(parents=True, exist_ok=True)
        regions = []
        for row in rows:
            if row["split"] != split:
                continue
            key = row["key"]
            ref = images[key]
            source = work / ref["path"]
            if hashlib.sha256(source.read_bytes()).hexdigest() != row["sha256"] or ref["sha256"] != row["sha256"]:
                raise ValueError(f"Changed reference: {key}")
            parts.append(f'<article class="{split}"><h2><a href="../en/{escape(ref["path"])}">'
                         f'{escape(source.stem)}</a> · {split}</h2>')
            with Image.open(source) as image:
                validate(row, image.size)
                for block in row["blocks"]:
                    name = key.replace("/", "_") + "_" + block["field"] + ".png"
                    with image.crop(block["box"]) as crop:
                        crop.save(folder / name)
                    ignore = list(exclusions(block["box"], row["symbols"]))
                    regions.append(dict(key=key, path=name, exclude=ignore, **block))
                    parts.append(f'<section><a href="{split}/{name}"><img src="{split}/{name}"></a>'
                                 f'<p lang="en"><b>{block["field"]}</b><br>{escape(block["text"])}</p></section>')
            parts.append("</article>")
        (folder / "expected.json").write_text(json.dumps(regions, ensure_ascii=False, indent=2), encoding="utf8")
        print(split, sum(r["split"] == split for r in rows), "images,", len(regions), "regions")
    (out / "index.html").write_text("\n".join(parts) + "</html>", encoding="utf8")
    print(out / "index.html")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("work", type=Path)
    export(parser.parse_args().work)
