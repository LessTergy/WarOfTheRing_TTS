# /// script
# requires-python = ">=3.11"
# dependencies = ["pypdfium2==5.13.0", "pillow==13.0.0", "pypdf==6.21.4", "opencv-python-headless==5.1.0.95", "numpy==2.5.5"]
# ///
"""B4.8 event typography inventory and blind sample generation."""
import argparse
import hashlib
import json
import os
import subprocess
from collections import Counter
from pathlib import Path
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[2]
WORK = ROOT / "dist/b48"
PX = .24
# size, leading, desired word and letter spacing
PRESETS = {
    "standard": (9.05, 9.9, 100, 0), "italic": (9, 10, 102, 0),
    "italicCompact": (8.75, 10, 102, 0), "combat": (8.85, 10, 105, 4),
    "combatCompact": (8.85, 10, 105, 0), "combatPlain": (8.85, 10, 100, 0),
    "condition": (8.85, 10, 104, 4), "conditionMedium": (8.35, 9.5, 104, 4),
    "intermediate": (8.75, 9.5, 100, 0), "medium": (8.5, 9.5, 100, 0),
    "mediumCompact": (8.35, 9.5, 100, 0), "dense": (8, 9, 100, 0),
    "last": (7.5, 9, 100, 0),
}
OPTIONS = {
    "upper": ["standard", "medium", "dense", "last"],
    "upperCondition": ["standard", "medium", "mediumCompact", "dense"],
    "discard": ["italic", "italicCompact", "medium", "dense"],
    "battleCondition": ["condition", "conditionMedium", "dense"],
    "battle": ["combat", "combatCompact", "combatPlain", "intermediate",
               "medium", "mediumCompact", "dense", "last"],
}
FONTS = {"upper": "Roman", "upperCondition": "Bold", "discard": "Italic",
         "battleCondition": "Bold", "battle": "Roman"}


def write(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf8")


def invoke(folder, name, job):
    from illustrator_export import COM
    script = folder / (name + ".jsx")
    source = (ROOT / "tool/illustrator" / (name + ".jsx")).read_text("utf8")
    script.write_text(source + "\n" + name[0].lower() + name[1:] + "(" + json.dumps(job) + ");", "utf8")
    result = subprocess.check_output(["powershell.exe", "-NoProfile", "-NonInteractive", "-Command", COM],
                                     env={**os.environ, "WOTR_EXPORT_SCRIPT": str(script)}, encoding="utf8")
    if result.strip() != "OK":
        raise RuntimeError(result)


def numbers(values):
    return [round(float(x), 4) for x in values.split(",") if x]


def inventory(folder, review, pages):
    html = (review / "galliard.html").read_text("utf-8-sig")
    cards, _ = json.JSONDecoder().raw_decode(html.split("const cards=")[1])
    truth, inputs = {}, {}
    for raw in (folder / "frames.tsv").read_text("utf-8-sig").splitlines():
        n, x, y, width, height, font, size, lead, tracking, sx, sy, style, indents, sizes, *lines = raw.split("\t")
        align, *spacing, auto = style.split(",")
        word, letter, glyph, margins = [numbers(",".join(spacing[i:i+3])) for i in (0, 3, 6, 9)]
        right = align.endswith("RIGHT")
        if font == "AlbertusExtraBold-Regular":
            role = "battleTitle" if right else "title"
            preset = role
        else:
            role, = [k for k, v in FONTS.items() if right == k.startswith("battle") and font == "GalliardStd-"+v]
            key = (*numbers(size+","+lead), word[1], letter[1])
            preset = next((k for k, v in PRESETS.items() if v == key), "custom")
        block = dict(role=role, lines=lines, preset=preset, font=font, box=numbers(",".join([x,y,width,height])),
                     size=numbers(sizes) or round(float(size), 4), leading=round(float(lead), 4),
                     tracking=float(tracking), scale=numbers(sx+","+sy), alignment=align.split(".")[-1],
                     word=word, letter=letter, glyph=glyph, indents=numbers(indents),
                     margins=margins+[float(spacing[-1])], hyphenation=auto=="true")
        truth.setdefault(n, []).append(block)
    if set(map(int, truth)) != set(range(1, pages+1)):
        raise ValueError("Incomplete inventory")
    for n, blocks in truth.items():
        card = cards[int(n)-1]
        if card["page"] != int(n) or [b["role"] for b in blocks if b["role"] not in FONTS] != ["title", "battleTitle"]:
            raise ValueError(n)
        inputs[n] = dict(card=card["card"], edges=card["edges"], w=card["w"], h=card["h"],
                         blocks=[dict(role=b["role"], lines=b["lines"]) for b in blocks])
    write(folder/"approved.json", truth)
    write(folder/"input.json", inputs)
    print(len(inputs), Counter(b["preset"] for bs in truth.values() for b in bs))


def candidates(inputs):
    for n, card in inputs.items():
        blocks = card["blocks"]
        for i, block in enumerate(blocks):
            role, lines = block["role"], block["lines"]
            right = role.startswith("battle")
            for preset in OPTIONS.get(role, []):
                if preset == "last" and i+1 < len(blocks) and blocks[i+1]["role"] != "battleTitle":
                    continue
                size, lead, word, letter = PRESETS[preset]
                yield dict(id=f"{n}-{i}-{preset}", lines=lines, right=right,
                           condition=role=="battleCondition", font="GalliardStd-"+FONTS[role],
                           width=132 if right else 133.92, height=len(lines)*lead+2,
                           size=size, lead=lead, word=word, letter=letter)


def sheets(inputs):
    result = []
    bottom = []
    for item in candidates(inputs):
        h = int(item["height"]/PX)+24
        if not result or min(bottom) + h > 4900:
            bottom = [10]*7
            result.append(dict(name=f"sheet{len(result):03}", width=4200, height=4900, items=[]))
        col = bottom.index(min(bottom))
        item.update(x=col*600+16, y=bottom[col])
        result[-1]["items"].append(item)
        bottom[col] += h
    return result


def render(folder):
    plans = sheets(json.loads((folder/"input.json").read_text("utf8")))
    # A failed COM job must never be scored with sheets from a prior run.
    with TemporaryDirectory(dir=folder) as temp:
        stage = Path(temp)
        invoke(folder, "EventSamples", dict(folder=stage.as_posix(), sheets=plans,
                                            log=(stage/"overflow.txt").as_posix()))
        files = []
        for sheet in plans:
            path, = (stage/"300ppi").glob(sheet["name"]+"-*.png")
            files.append(path)
        (folder/"300ppi").mkdir(exist_ok=True)
        (folder/"sheets.json").unlink(missing_ok=True)
        for path in files:
            path.replace(folder/"300ppi"/path.name)
        (stage/"overflow.txt").replace(folder/"overflow.txt")
        write(folder/"sheets.json", plans)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage", choices=["read", "inventory", "render", "rank", "report"])
    parser.add_argument("--folder", type=Path, default=WORK/"presets")
    parser.add_argument("--review", type=Path, default=WORK/"review")
    parser.add_argument("--source", type=Path)
    parser.add_argument("--exports", type=Path, help="Approved PNG directory, used only by report")
    parser.add_argument("--pages", type=int, default=96)
    args = parser.parse_args()
    folder = args.folder.resolve()
    folder.mkdir(parents=True, exist_ok=True)
    if args.stage == "read":
        from illustrator_checks import check_fonts
        if not args.source:
            parser.error("read requires --source")
        src = args.source.resolve()
        if not check_fonts([src]):
            raise RuntimeError("Missing fonts")
        def digest():
            with src.open("rb") as stream:
                return hashlib.file_digest(stream, "sha256").hexdigest()
        before = digest()
        invoke(folder, "EventInventory", dict(source=src.as_posix(), pages=args.pages,
                                               output=(folder/"frames.tsv").as_posix()))
        if digest() != before:
            raise RuntimeError("Source changed")
        write(folder/"source.json", dict(path=str(src), sha256=before))
    if args.stage in ("inventory", "read"):
        inventory(folder, args.review, args.pages)
    elif args.stage == "render":
        render(folder)
    elif args.stage == "rank":
        from event_match import predict
        predict(folder, args.review)
    else:
        if not args.exports:
            parser.error("report requires --exports")
        from event_report import report
        report(folder, args.review, args.exports)


if __name__ == "__main__":
    main()
