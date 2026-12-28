# /// script
# requires-python = ">=3.10"
# dependencies = ["pypdfium2==5.13.0", "pillow==13.0.0", "pypdf==6.21.4"]
# ///
"""Read-only checks for PDF-compatible Illustrator card files."""
import argparse
import math
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
from collections import defaultdict
from contextlib import closing
from pathlib import Path

import pypdfium2 as pdfium
from PIL import ImageChops, ImageDraw
from pypdf import PdfReader


def required_fonts(path):
    names = set()
    seen = set()

    def scan(resources):
        if not resources or id(resources) in seen:
            return
        seen.add(id(resources))
        for ref in (resources["/Font"].values() if "/Font" in resources else ()):
            name = str(ref.get_object()["/BaseFont"]).removeprefix("/")
            names.add(re.sub(r"^[A-Z]{6}\+", "", name))
        if "/XObject" in resources:
            for ref in resources["/XObject"].values():
                obj = ref.get_object()
                if obj.get("/Subtype") == "/Form" and "/Resources" in obj:
                    scan(obj["/Resources"])

    with path.open("rb") as stream:
        reader = PdfReader(stream)
        root = reader.trailer["/Root"]
        if "/Metadata" in root:
            for node in ET.fromstring(root["/Metadata"].get_data()).iter():
                if node.tag.endswith("}fontName") and node.text:
                    names.add(node.text.strip())
                for key, value in node.attrib.items():
                    if key.endswith("}fontName"):
                        names.add(value.strip())
        for page in reader.pages:
            if "/Resources" in page:
                scan(page["/Resources"])
    if not names or "" in names:
        raise ValueError(f"{path.name}: cannot establish font requirements")
    return names


def illustrator_fonts():
    # Only query the application. Opening a document could already substitute fonts.
    query = r"""
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$app = New-Object -ComObject Illustrator.Application
$app.DoJavaScript('(function(){var a=[], f=app.textFonts; for(var i=0;i<f.length;i++) a.push(f[i].name); return a.join("\n");})()')
"""
    result = subprocess.run(["powershell.exe", "-NoProfile", "-NonInteractive", "-Command", query],
                            capture_output=True, encoding="utf-8", timeout=90)
    available = set(result.stdout.strip().splitlines())
    if result.returncode or not available:
        raise RuntimeError("Cannot read Illustrator fonts: " + result.stderr[:300])
    return available


def check_fonts(files):
    required = {path: required_fonts(path) for path in files}
    available = illustrator_fonts()
    ok = True
    for path, names in required.items():
        missing = sorted(names - available)
        print(f"{path.name}: {len(names)} faces, {len(missing)} missing", *missing)
        if missing:
            ok = False
    return ok


def regions(specs, count):
    result = defaultdict(list)
    for spec in specs:
        page, coords = spec.split(":", 1)
        number = int(page)
        left, top, right, bottom = map(float, coords.split(","))
        if not (1 <= number <= count and 0 <= left < right <= 100 and 0 <= top < bottom <= 100):
            raise ValueError(f"Invalid edit region: {spec}")
        result[number].append((left, top, right, bottom))
    return result


def render(page):
    # 360 dpi covers the native atlas cell resolution of the card sets.
    with closing(page.render(scale=5)) as bitmap:
        return bitmap.to_pil().convert("RGB")


def unexpected(before, after, allowed):
    diff = ImageChops.difference(before, after)
    draw = ImageDraw.Draw(diff)
    w, h = diff.size
    for left, top, right, bottom in allowed:
        draw.rectangle((math.floor(left*w/100), math.floor(top*h/100),
                        math.ceil(right*w/100)-1, math.ceil(bottom*h/100)-1), fill=0)
    return diff.getbbox()


def compare(original, copy, specs):
    with closing(pdfium.PdfDocument(original)) as source, closing(pdfium.PdfDocument(copy)) as saved:
        count = len(source)
        if not count or count != len(saved):
            raise ValueError(f"Artboard count: {count} -> {len(saved)}")
        allowed = regions(specs, count)
        errors = []
        for i in range(count):
            with closing(source[i]) as a, closing(saved[i]) as b:
                if a.get_size() != b.get_size() or a.get_rotation() != b.get_rotation():
                    errors.append((i+1, "geometry"))
                    continue
                box = unexpected(render(a), render(b), allowed.get(i+1, ()))
                if box:
                    errors.append((i+1, box))
        print(f"{copy.name}: {count} artboards, {len(errors)} unexpected", flush=True)
        for number, detail in errors:
            print(f"  {number}: {detail}")
        return not errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    fonts = commands.add_parser("fonts")
    fonts.add_argument("files", nargs="+", type=Path)
    visual = commands.add_parser("compare")
    visual.add_argument("original", type=Path)
    visual.add_argument("copy", type=Path)
    visual.add_argument("--allow", action="append", default=[], metavar="PAGE:L,T,R,B",
                        help="1-based page and rectangle in percent from top left, repeatable")
    args = parser.parse_args()
    if args.command == "fonts":
        return check_fonts(args.files)
    return compare(args.original, args.copy, args.allow)


if __name__ == "__main__":
    try:
        sys.exit(0 if main() else 1)
    except Exception as error:
        sys.exit(f"Check failed: {error}")
