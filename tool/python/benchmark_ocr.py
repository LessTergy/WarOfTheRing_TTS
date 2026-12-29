# /// script
# requires-python = "==3.12.*"
# dependencies = [
#   "numpy==2.6.0", "pillow==13.0.0", "rapidfuzz==4.0.1", "tesserocr==2.13.0",
#   "rapidocr==3.10.1", "onnxruntime==1.32.0", "opencv-python-headless==5.1.0.95"
# ]
# ///
"""Compare local OCR on the fixed English card reference, never on a full deck."""
import argparse
import hashlib
import json
import os
import re
import sys
from pathlib import Path
from time import perf_counter

import numpy as np
from PIL import Image, ImageOps
from rapidfuzz.distance import Levenshtein

PAD = 20
MODELS = {
    "eng.traineddata": "8280aed0782fe27257a68ea10fe7ef324ca0f8d85bd2fd145d1c2b560bcb66ba",
    "ch_PP-OCRv5_det_mobile.onnx": "4d97c44a20d30a81aad087d6a396b08f786c4635742afc391f6621f5c6ae78ae",
    "en_PP-OCRv5_rec_mobile.onnx": "c3461add59bb4323ecba96a492ab75e06dda42467c9e3d0c18db5d1d21924be8",
}


def offline(event, args):
    if event in ("socket.connect", "socket.getaddrinfo", "socket.sendto"):
        raise RuntimeError(f"Network disabled: {event}")


def prepare(image, exclude, contrast):
    pixels = np.array(image.convert("RGB"))
    background = np.median(pixels, axis=(0, 1)).astype(np.uint8)
    for x, y, right, bottom in exclude:
        pixels[y:bottom, x:right] = background
    image = Image.fromarray(pixels)
    if contrast:
        image = ImageOps.autocontrast(image.convert("L"), cutoff=(1, 35)).convert("RGB")
        background = (255, 255, 255)
    return ImageOps.expand(image, PAD, tuple(map(int, background)))


def tesseract(root):
    import tesserocr as tess

    api = tess.PyTessBaseAPI(path=str(root), lang="eng", psm=tess.PSM.SINGLE_BLOCK,
                             oem=tess.OEM.LSTM_ONLY)

    def recognize(image):
        api.SetImage(image)
        api.Recognize()
        level = tess.RIL.TEXTLINE
        if not api.GetUTF8Text().strip():
            return []
        return [(line.GetUTF8Text(level).rstrip("\n"), line.Confidence(level) / 100,
                 line.BoundingBox(level)) for line in tess.iterate_level(api.GetIterator(), level)]

    return recognize


def paddle(root):
    from rapidocr import RapidOCR, LangRec, ModelType, OCRVersion

    engine = RapidOCR(params={
        "Global.model_root_dir": str(root.resolve()),
        "Global.use_cls": False, "Global.text_score": 0.0,
        "EngineConfig.onnxruntime.intra_op_num_threads": 1,
        "EngineConfig.onnxruntime.inter_op_num_threads": 1,
        "Det.ocr_version": OCRVersion.PPOCRV5, "Det.model_type": ModelType.MOBILE,
        "Det.limit_type": "max", "Det.limit_side_len": 1280,
        "Rec.ocr_version": OCRVersion.PPOCRV5, "Rec.model_type": ModelType.MOBILE,
        "Rec.lang_type": LangRec.EN,
    })

    def recognize(image):
        result = engine(np.array(image)[:, :, ::-1].copy(), use_cls=False)
        lines = []
        for i, text in enumerate(result.txts or ()):
            box = (0, 0, *image.size)
            if result.boxes is not None:
                points = result.boxes[i]
                box = (*points.min(axis=0), *points.max(axis=0))
            lines.append((text, float(result.scores[i]), box))
        return lines

    return recognize


def normalize(text):
    text = text.translate(str.maketrans("‘’“”‐‑–—", "''\"\"----")).casefold()
    text = re.sub(r"(?<=\w)-[ \t]*\r?\n\s*(?=\w)", "", text)
    return " ".join(text.split())


def score(row, lines):
    raw = "\n".join(line["text"] for line in lines)
    actual, expected = normalize(raw), normalize(row["text"])
    flags = []
    if not actual:
        flags.append("missing")
    if any(line["confidence"] < 0.9 for line in lines):
        flags.append("low")
    if actual != expected:
        flags.append("mismatch")
    return dict(**row, lines=lines, raw=raw, flags=flags,
                title=row["field"] in ("title", "combatTitle", "subtitle"),
                edits=Levenshtein.distance(actual, expected), chars=len(expected),
                strict=" ".join(raw.split()) == " ".join(row["text"].split()))


def measure(folder, recognize, contrast):
    results = []
    for row in json.loads((folder / "expected.json").read_bytes()):
        with Image.open(folder / row["path"]) as source:
            start = perf_counter()
            image = prepare(source, row["exclude"], contrast)
            lines = []
            for text, confidence, box in recognize(image):
                coords = [max(lo, min(hi, lo + round(float(v)) - PAD))
                          for lo, hi, v in zip(row["box"][:2] * 2, row["box"][2:] * 2, box)]
                lines.append(dict(text=text, confidence=confidence, box=coords))
            elapsed = perf_counter() - start
        results.append(dict(score(row, lines), seconds=elapsed))
    return results


def metrics(rows):
    titles = [r for r in rows if r["title"]]
    body = [r for r in rows if not r["title"]]
    return dict(blocks=len(rows), missing=sum("missing" in r["flags"] for r in rows),
                titles=len(titles), exact=sum(not r["edits"] for r in titles),
                strictTitles=sum(r["strict"] for r in titles),
                edits=sum(r["edits"] for r in body), chars=sum(r["chars"] for r in body),
                wrong=sum(bool(r["edits"]) for r in rows),
                low=sum("low" in r["flags"] for r in rows),
                seconds=round(sum(r["seconds"] for r in rows), 3))


def save(file, value):
    file.write_text(json.dumps(value, ensure_ascii=False, indent=2), encoding="utf-8")


def review_flags(left, right):
    flags = []
    if any("missing" in r["flags"] for r in (left, right)):
        flags.append("missing")
    if normalize(left["raw"]) != normalize(right["raw"]):
        flags.append("disagree")
    return flags


def rank(stats):
    return stats["missing"], -stats["exact"], stats["edits"], stats["seconds"]


def report(folder, results, summary, output):
    from html import escape

    parts = ['''<!doctype html><html lang="ru"><meta charset="utf-8">
<title>Сверка OCR · EN</title>
<style>
body{max-width:1450px;margin:3vw auto;padding:0 2vw;font:17px/1.45 system-ui;color:#172937;background:#f2f5f7}
article{background:white;border-radius:12px;padding:18px;margin:18px 0}
section{display:grid;grid-template-columns:repeat(auto-fit,minmax(280px,1fr));gap:18px}
img{max-width:100%;max-height:450px}p{white-space:pre-wrap;overflow-wrap:anywhere}
mark{background:#ffdfaa}b{color:#006860}input:checked~article.ok{display:none}
</style><h1>Английские карты · контрольная выборка</h1>''']
    for name in results:
        stats = summary["test"][name]
        parts.append(f'<p><b>{name}</b> · заголовки {stats["exact"]}/{stats["titles"]} · '
                     f'ошибки текста {stats["edits"]}/{stats["chars"]} · {stats["seconds"]} с</p>')
    parts.append('<input type="checkbox" id="errors" checked> '
                 '<label for="errors">Только отличия от эталона после нормализации</label>')
    for pair in zip(*results.values(), strict=True):
        row = pair[0]
        state = "error" if any(r["edits"] for r in pair) else "ok"
        image = escape((folder / row["path"]).resolve().as_uri())
        parts.append(f'<article class="{state}"><b>{escape(row["key"])} · {escape(row["field"])}</b>'
                     f'<section><a href="{image}"><img src="{image}" alt="Фрагмент"></a>'
                     f'<div>Эталон<p>{escape(row["text"])}</p></div>')
        for name, result in zip(results, pair):
            label = f'<mark>Правок · {result["edits"]}</mark>' if result["edits"] else 'Совпадает'
            parts.append(f'<div>{name} · {label}<p>{escape(result["raw"])}</p></div>')
        parts.append('</section></article>')
    output.write_text("\n".join(parts) + "</html>", encoding="utf-8")


def verify_models(root, download=False):
    if download:
        from urllib.request import urlopen
        root.mkdir(parents=True, exist_ok=True)
    for name, digest in MODELS.items():
        file = root / name
        if download and not file.exists():
            if name == "eng.traineddata":
                url = "https://raw.githubusercontent.com/tesseract-ocr/tessdata_best/main/" + name
            else:
                task = "det" if "_det_" in name else "rec"
                url = ("https://www.modelscope.cn/models/RapidAI/RapidOCR/resolve/"
                       f"v3.10.0/onnx/PP-OCRv5/{task}/{name}")
            with urlopen(url, timeout=90) as response:
                data = response.read()
            if hashlib.sha256(data).hexdigest() != digest:
                raise ValueError(f"Unexpected download: {name}")
            file.write_bytes(data)
        if hashlib.sha256(file.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Unexpected model: {name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--prepare", action="store_true", help="Download missing models and exit")
    args = parser.parse_args()
    root = args.output / "models"
    verify_models(root, args.prepare)
    if args.prepare:
        return
    os.environ["OMP_THREAD_LIMIT"] = "1"
    sys.addaudithook(offline)
    engines = {"tesseract": tesseract(root), "paddle": paddle(root)}
    summary = {"models": MODELS, "dev": {}, "contrast": {}, "test": {}}
    for name, engine in engines.items():
        scores = []
        for contrast in (False, True):
            rows = measure(args.reference / "dev", engine, contrast)
            save(args.output / f"dev-{name}-{int(contrast)}.json", rows)
            scores.append(metrics(rows))
        summary["dev"][name] = scores
        summary["contrast"][name] = rank(scores[1]) < rank(scores[0])

    results = {}
    folder = args.reference / "test"
    for name, engine in engines.items():
        rows = measure(folder, engine, summary["contrast"][name])
        results[name] = rows
        summary["test"][name] = metrics(rows)
        save(args.output / f"test-{name}.json", rows)
    queue = [a["path"] for a, b in zip(*results.values(), strict=True) if review_flags(a, b)]
    summary["review"] = queue
    for name, rows in results.items():
        summary["test"][name]["missedByReview"] = sum(
            bool(r["edits"]) and r["path"] not in queue for r in rows)
    save(args.output / "summary.json", summary)
    report(folder, results, summary, args.output / "index.html")
    print(summary["test"], "Review:", len(queue))


if __name__ == "__main__":
    main()
