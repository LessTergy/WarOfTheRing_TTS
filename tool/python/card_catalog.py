# /// script
# requires-python = "==3.12.*"
# dependencies = [
#   "numpy==2.6.0", "pillow==13.0.0", "rapidfuzz==4.0.1", "tesserocr==2.13.0",
#   "rapidocr==3.10.1", "onnxruntime==1.32.0", "opencv-python-headless==5.1.0.95",
#   "pypdfium2==5.13.0"
# ]
# ///
"""Local English OCR and review for a pinned card snapshot."""
import argparse
import hashlib
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from PIL import Image

import benchmark_ocr as ocr
import card_review as review
from card_reference import ROOT, FIXTURE, read, exclusions

ENGINES = {}
PAD = ocr.PAD


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def init(models):
    os.environ["OMP_THREAD_LIMIT"] = "1"
    sys.addaudithook(ocr.offline)
    ENGINES.update(paddle=ocr.paddle(models), tesseract=ocr.tesseract(models))


def recognize(img, box, engine, symbols=()):
    crop = ocr.prepare(img.crop(box), exclusions(box, symbols), True)
    lines = []
    for text, confidence, coords in ENGINES[engine](crop):
        bounds = [max(lo, min(hi, lo + round(float(v)) - PAD))
                  for lo, hi, v in zip(box[:2] * 2, box[2:] * 2, coords)]
        lines.append(dict(text=text, confidence=round(confidence, 4), box=bounds))
    return lines


def detect(job):
    file, cache, digest = job
    if sha(file) != digest:
        raise ValueError(f"Wrong PNG: {file}")
    if cache.exists():
        return
    with Image.open(file) as img:
        lines = recognize(img, [0, 0, *img.size], "paddle")
        ocr.save(cache, dict(size=img.size, lines=lines))


def layout(key, source):
    if "." in key:
        return "front" if key.endswith(".ImageURL") else "back"
    atlas = source["en"]["path"].split(".")[1]
    page = source["page"]
    if atlas.endswith("Factions"):
        return "faction"
    if key == "077edc/077edc/206829":
        return "special"
    if atlas == "companions" or (atlas == "fateOfErebor" and page in (5, 6)):
        return "character"
    if source["file"].startswith("Warriors") and (7 <= page <= 12 or 40 <= page <= 45):
        return "battle"
    return "event"


def divider(img):
    # The long horizontal rule survives changes in type size and atlas resolution.
    a = ocr.np.asarray(img.convert("L"), dtype=float)
    h, w = a.shape
    a = a[:, int(w * .30):int(w * .85)]
    gap = round(h * .0025)
    delta = ocr.np.abs(a[gap:] - a[:-gap])
    cut = int(h * .41)
    score = ocr.np.mean(delta > 35, axis=1)
    return int(ocr.np.argmax(score[cut:int(h * .73)]) + cut + gap // 2)


def trim(lines, box, size):
    # Keep uncertain large margins: a missed line must still reach Tesseract.
    w, h = size
    x, y, a, b = box
    parts = []
    for line in lines:
        left, top, right, bottom = line["box"]
        if (x <= (left + right) / 2 < a and y <= (top + bottom) / 2 < b
                and bottom - top < .07*h and len(line["text"].strip()) > 1):
            parts.append((top, bottom))
    if not parts:
        return box
    start, end = min(p[0] for p in parts), max(p[1] for p in parts)
    if start - y < .055*h:
        y = max(y, start - 1)
    if b - end < .065*h:
        b = min(b, end + 1)
    return [max(x, round(.132*w)), y, min(a, round(.868*w)), b]


def segment(img, kind, lines):
    w, h = img.size
    blocks, symbols = [], []

    def add(field, box):
        bounds = list(map(round, box))
        if kind not in ("front", "back"):
            bounds = trim(lines, bounds, img.size)
        blocks.append(dict(field=field, box=bounds))

    if kind in ("front", "back"):
        add("title", [320, 145, 1728, 298])
        if kind == "front":
            add("condition", [180, 300, 1868, 690])
        else:
            add("left", [160, 310, 1010, 1650])
            add("right", [1037, 310, 1890, 1650])
        return blocks, symbols

    def rows(top, bottom):
        return sorted([l["box"] for l in lines if top <= l["box"][1] < bottom
                       and l["box"][3] - l["box"][1] < .07*h
                       and l["box"][2] - l["box"][0] > w * .075], key=lambda b: b[1])

    if kind == "character":
        add("title", [.29*w, .065*h, .88*w, .113*h])
        add("subtitle", [.29*w, .113*h, .88*w, .157*h])
        body = rows(.158*h, .92*h)
        cuts = [.158*h]
        for prev, cur in zip(body, body[1:]):
            if cur[1] - prev[3] > .011*h:
                cuts.append((prev[3] + cur[1]) / 2)
        cuts.append(.925*h)
        for i, (start, end) in enumerate(zip(cuts, cuts[1:]), 1):
            add(f"body{i}", [.125*w, start, .875*w, end])
        symbols.append([round(.755*w), round(.16*h), round(.88*w), round(.425*h)])
        return blocks, symbols

    def heading(start, battle):
        candidates = rows(start - .008*h, start + .16*h)
        if not candidates or candidates[0][1] > start + .05*h:
            return start + .085*h
        last = candidates[0]
        for line in candidates[1:]:
            spacing = .041 if kind == "battle" else .040
            if battle and (line[1] - last[1] > spacing*h or line[3] - line[1] < .037*h):
                return (last[3] + line[1]) / 2
            if not battle and line[0] < .24*w:
                return (last[3] + line[1]) / 2
            last = line
        return last[3] + .003*h

    single = kind == "battle"
    split = heading(.063*h, single)
    add("combatTitle" if single else "title",
        [.28*w, .063*h, (.88 if single else .72)*w, split])
    boundary = divider(img) if kind == "event" else .92*h
    if kind in ("faction", "battle", "special"):
        body = rows(split, .75*h)
        boundary = min(.76*h, max([b[3] for b in body] + [.50*h]) + .005*h)
    add("combatEffect" if single else "effect", [.124*w, split, .876*w, boundary])
    if kind == "event":
        cut = heading(boundary, True)
        add("combatTitle", [.286*w, boundary, .878*w, cut])
        add("combatEffect", [.124*w, cut, .878*w, .923*h])
        # Mask only unoccupied corners of the combat icon and event emblem.
        for corner in ([.12*w, cut, .264*w, cut + .055*h],
                       [.787*w, boundary - .045*h, .88*w, boundary]):
            if not any(list(exclusions(corner, [l["box"]])) for l in lines
                       if len(l["text"]) > 3 and l["box"][3] - l["box"][1] < .07*h):
                symbols.append(list(map(round, corner)))
        symbols.extend([[round(.12*w), round(.88*h), round(.19*w), round(.925*h)],
                        [round(.12*w), boundary, round(.27*w), boundary + round(.047*h)]])
        # Initiative ranges and icons can be mistaken for words or rule numbers.
        for line in lines:
            x, y, right, bottom = line["box"]
            if len(line["text"]) > 3 or bottom - y > .06*h:
                continue
            if (x > .77*w and boundary - .06*h < y < boundary) or (
                    y > .885*h and right < .25*w):
                symbols.append([x-4, y-4, right+4, bottom+4])
    return blocks, symbols


def transcribe(job):
    file, cache, target, key, kind, fixture = job
    data = read(cache)
    with Image.open(file) as img:
        if fixture:
            blocks, symbols = fixture["blocks"], fixture["symbols"]
        else:
            blocks, symbols = segment(img, kind, data["lines"])
        signature = fingerprint([cache.stem, blocks, symbols, ocr.MODELS])
        if target.exists() and read(target)["signature"] == signature:
            return
        fields = []
        for b in blocks:
            box = b["box"]
            if not (0 <= box[0] < box[2] <= img.width and 0 <= box[1] < box[3] <= img.height):
                raise ValueError((key, box))
            fields.append(dict(**b, **{name: recognize(img, box, name, symbols) for name in ENGINES}))
        ocr.save(target, dict(key=key, signature=signature, sha256=cache.stem, symbols=symbols,
                              size=img.size, fields=fields))


def fingerprint(obj):
    return hashlib.sha256(json.dumps(obj, sort_keys=True).encode()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("work", type=Path)
    parser.add_argument("--models", type=Path, default=Path("dist/b43/models"))
    parser.add_argument("--workers", type=int, default=5)
    parser.add_argument("--decisions", type=Path)
    parser.add_argument("--registry", type=Path, help="Write verified bindings and approved fields")
    args = parser.parse_args()
    ocr.verify_models(args.models)
    index = review.load(args.work / "en/index.json")
    if index["snapshot"] != args.work.name:
        raise ValueError("Wrong snapshot folder")
    out = args.work / "catalog"
    cache = out / "detect"
    cache.mkdir(parents=True, exist_ok=True)
    jobs = [(args.work / "en" / r["path"], cache / (r["sha256"] + ".json"), r["sha256"])
            for r in index["images"].values()]
    folder = ROOT / "dist/card-sources" / index["snapshot"]
    snapshot = review.load(folder / "index.json")
    fixture = {r["key"]: r for r in read(FIXTURE)}
    sources = review.validate(index, snapshot, fixture)
    layouts = {k: layout(k, src) for k, src in sources.items()}
    titles = review.russian(snapshot, folder, sources, layouts)
    decisions = review.decisions(args.registry, args.decisions, index["snapshot"])
    raw = out / "raw"
    raw.mkdir(exist_ok=True)
    tasks = [(file, path, raw / (key.replace("/", "_") + ".json"), key,
              layouts[key], fixture.get(key))
             for key, (file, path, _) in zip(index["images"], jobs)]
    with ProcessPoolExecutor(args.workers, initializer=init, initargs=(args.models,)) as pool:
        list(pool.map(detect, jobs))
        list(pool.map(transcribe, tasks))
    review.publish(args.work, index, sources, layouts, titles, decisions, args.registry)


if __name__ == "__main__":
    main()
