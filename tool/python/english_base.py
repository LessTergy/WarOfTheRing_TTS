# /// script
# requires-python = ">=3.11"
# dependencies = ["pypdfium2==5.13.0", "pillow==13.0.0", "pypdf==6.21.4"]
# ///
"""Generate a separate English base from the approved, untagged G/C pilot."""
import json
import os
import re
import shutil
import subprocess
from collections import defaultdict
from contextlib import closing
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.parse import unquote

from PIL import Image, ImageChops

import illustrator_export as export
from atlas_cache import digest, profiles, signature
from base_layout import layout
from english_pilot import BASE, JS, PAGES, ROOT
from illustrator_checks import check_fonts, compare, pdfium, required_fonts

PILOT = "6457ad01ff08a323ddb0f1a81169459e1bfe0e55afa7a175c7ff8b446e93a2e0"
NAME = "War of the Ring Second Edition.ai"
CATALOG = ROOT / "mod/locales/cards/catalog.json"
WORK = ROOT / "dist/b48"
SOURCE = ROOT / "dist/b47/EnglishPilot-GC.ai"
TARGETS = set(range(1,111)) - PAGES.keys()


def read_frames(path):
    frames = defaultdict(list)
    for row in path.read_text("utf-8-sig").splitlines():
        p, index, kind, layer, locked, thread, bounds, face, encoded = row.split("\t")
        if kind != "TextType.AREATEXT" or int(p) not in TARGETS:
            continue
        if layer != "Текст" or locked != "false" or thread != "1":
            raise ValueError(f"Unexpected source layer or link: {p}/{index}")
        frames[int(p)].append(dict(id=int(index), b=[round(float(t),4) for t in bounds.split(",")],
                                   font=face, text=unquote(encoded), kind="AREATEXT",
                                   layer=layer, locked=locked, thread=thread))
    if set(frames) != TARGETS:
        raise ValueError("Incomplete Illustrator inventory")
    return frames


def approved_fields(cards):
    result = {}
    for card in cards.values():
        n = card["page"]
        if card["file"] != NAME or n in PAGES:
            continue
        fields = {}
        for f in card["fields"]:
            value = f.get("text") or (f.get("draft") if f.get("reviewedBy") == "Codex" else None)
            if not value or re.search("[А-Яа-яЁё]",value) or f["field"] in fields:
                raise ValueError(f"Invalid English field on {n}: {f['field']}")
            fields[f["field"]] = value
        if n in result or (list(fields)[:2] != (["title","effect"] if n <= 96 else ["title","subtitle"])):
            raise ValueError(f"Unexpected catalog binding on {n}")
        result[n] = fields
    if set(result) != TARGETS:
        raise ValueError("Incomplete or unexpected base page set")
    return result


def plan(frames):
    fields = approved_fields(json.loads(CATALOG.read_text("utf8"))["cards"])
    pages = []
    for n in sorted(fields):
        old = frames[n]
        divider = round(max(f["b"][1] for f in old if "Trajan" in f["font"]),3)
        blocks, errors = layout(n,fields[n],divider)
        if errors:
            raise ValueError(f"Insufficient space on {n}: {errors}")
        pages.append(dict(page=n,old=old,blocks=blocks))
    return pages


def regions(source, pages):
    specs = []
    with closing(pdfium.PdfDocument(source)) as doc:
        for row in pages:
            n = row["page"]
            with closing(doc[n-1]) as page, closing(page.get_textpage()) as text:
                w,h = page.get_size()
                glyphs = []
                for i in range(text.count_chars()):
                    if text.get_text_range(i,1).strip():
                        x,y,right,top = text.get_charbox(i)
                        glyphs.append((x,h-top,right,h-y))
                boxes = []
                for old in row["old"]:
                    left,top,right,bottom = old["b"]
                    ink = [g for g in glyphs if left <= (g[0]+g[2])/2 <= right
                           and top <= (g[1]+g[3])/2 <= bottom]
                    boxes.append((min([left]+[g[0] for g in ink]),min([top]+[g[1] for g in ink]),
                                  max([right]+[g[2] for g in ink]),max([bottom]+[g[3] for g in ink])))
                for b in row["blocks"]:
                    # Area text capitals can project above the text path by up to 2 pt.
                    boxes.append((b["x"],b["y"]-2,b["x"]+b["w"],b["y"]+b["h"]))
                for l,t,r,bottom in boxes:
                    # One comparison pixel at 360 ppi.
                    specs.append(f"{n}:" + ",".join(f"{100*v/d:.6f}" for v,d in
                                 zip((l-.2,t-.2,r+.2,bottom+.2),(w,h,w,h))))
    return specs


def invoke(folder, job):
    script = folder / "base.jsx"
    script.write_text((JS/"EnglishBase.jsx").read_text("utf8") +
                      "\nenglishBase(" + json.dumps(job) + ");","utf8")
    result = subprocess.check_output(["powershell.exe","-NoProfile","-NonInteractive","-Command",export.COM],
                                     env={**os.environ,"WOTR_EXPORT_SCRIPT":str(script)},encoding="utf8")
    if result.strip() != "OK":
        raise RuntimeError(result)


def job_for(source, output, pages, verify):
    names = sorted({run[1] for row in pages for b in row["blocks"] for run in b["runs"]})
    return dict(pages=pages,source=source.as_posix(),output=output.as_posix(),verify=verify,
                save=not verify,report=(output.parent/"wrap.txt").as_posix(),fonts=names)


def verify_ai(source, output, pages):
    if profiles(output) or required_fonts(output) != required_fonts(source):
        raise ValueError("Changed ICC profile or font set")
    if not compare(source,output,regions(source,pages)):
        raise ValueError("Unexpected change outside text frames")
    with TemporaryDirectory(dir=output.parent) as tmp:
        invoke(Path(tmp),job_for(output,output,pages,True))
