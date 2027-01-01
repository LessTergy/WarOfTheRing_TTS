# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy==2.5.5", "pillow==13.0.0"]
# ///
"""Verify the frozen Galliard viewer and optionally package its local images."""
import argparse
import json
import re
from pathlib import Path
from zipfile import ZipFile

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
VIEWER = Path(__file__).with_suffix(".html")


def edges(image):
    """Measure TTS trim in left, top, right, bottom order, then original size."""
    gray = np.asarray(image.convert("L"))

    def edge(rows):
        strip = rows[15:50, 200:-200]
        hits = np.flatnonzero(np.median(strip, axis=1) < 190)
        if not len(hits):
            raise ValueError("TTS border not found")
        return 15 + int(hits[0])

    return [edge(rows) for rows in (gray.T, gray, gray.T[::-1], gray[::-1])] + list(image.size)


def assets(folder):
    html = VIEWER.read_text("utf-8-sig")
    decode = json.JSONDecoder().raw_decode
    cards, _ = decode(html.split("const cards=", 1)[1])
    quoted, _ = decode(html.split("const quoted=new Set(", 1)[1])
    events, = re.findall(r"c\.page<=96\?'(events-[a-f0-9]+)/'", html)
    if [c["page"] for c in cards] != list(range(1, 111)):
        raise ValueError("Expected 110 base cards in order")
    for card in cards:
        n = card["page"]
        source = events if n <= 96 else "quoted" if n in quoted else "gallproof"
        exported = folder/source/f"{n}.png"
        original = folder/"tts"/f"{n}.png"
        with Image.open(exported) as image:
            if image.size != (card["w"], card["h"]):
                raise ValueError(f"Unexpected size: {exported}")
            image.verify()
        with Image.open(original) as image:
            if edges(image) != card["edges"]:
                raise ValueError(f"TTS trim differs: {original}")
        yield exported
        yield original


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--folder", type=Path, default=ROOT/"dist/b48/review")
    parser.add_argument("--archive", type=Path, help="Create a new portable ZIP without replacing an existing one")
    args = parser.parse_args()
    files = list(assets(args.folder))
    print(f"Verified {len(files)//2} pairs")
    if args.archive:
        args.archive.parent.mkdir(parents=True, exist_ok=True)
        with ZipFile(args.archive, "x") as archive:
            archive.write(VIEWER, VIEWER.name)
            for path in files:
                archive.write(path, path.relative_to(args.folder))
        with ZipFile(args.archive) as archive:
            bad = archive.testzip()
            if bad:
                raise ValueError(f"CRC mismatch: {bad}")
        print(args.archive)


if __name__ == "__main__":
    main()
