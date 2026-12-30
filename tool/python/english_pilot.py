# /// script
# requires-python = ">=3.11"
# dependencies = ["pypdfium2==5.13.0", "pillow==13.0.0", "pypdf==6.21.4"]
# ///
"""Run the two approved English trial pages on an isolated base copy."""
import argparse
import json
import os
import shutil
import subprocess
from contextlib import closing
from pathlib import Path
from tempfile import TemporaryDirectory

import illustrator_export as export
from atlas_cache import digest, profiles
from illustrator_checks import check_fonts, compare, pdfium, required_fonts

ROOT = Path(__file__).resolve().parents[2]
JS = ROOT / "tool/illustrator"
BASE = "08c6cf3a785445fd23d30979a55f7380e859dda928578a1095469a8c4cd98464"
PAGES = {22: "ba06c3/ff6585/206421", 98: "02f2cc/02f2cc/208601"}


def frame_regions(baseline, layout):
    """Illustrator area frames in points, plus ink overhang from the original only."""
    specs = []
    with closing(pdfium.PdfDocument(baseline)) as doc:
        for number in PAGES:
            with closing(doc[number-1]) as page, closing(page.get_textpage()) as text:
                w, h = page.get_size()
                glyphs = []
                for i in range(text.count_chars()):
                    if text.get_text_range(i, 1).strip():
                        x, y, right, top = text.get_charbox(i)
                        glyphs.append((x, h-top, right, h-y))
                for rule in layout:
                    if rule["page"] != number:
                        continue
                    left, top, right, bottom = rule["bounds"]
                    ink = [g for g in glyphs if left <= (g[0]+g[2])/2 <= right
                           and top <= (g[1]+g[3])/2 <= bottom]
                    if not ink:
                        raise ValueError(f"No source text in {number}: {rule['field']}")
                    # The capitals of Trajan project above the area text path.
                    # Account for one antialiasing pixel at the 360 ppi comparison scale.
                    pixel = 72 / 360
                    box = (min(left, min(g[0] for g in ink)-pixel),
                           min(top, min(g[1] for g in ink)-pixel),
                           max(right, max(g[2] for g in ink)+pixel),
                           max(bottom, max(g[3] for g in ink)+pixel))
                    # Check the old and approved frames separately, keeping any gap protected.
                    x, y = rule["x"], rule["y"]
                    target = (x, y, x + rule["width"], y + rule["height"])
                    for bounds in (box, target):
                        specs.append(f"{number}:" + ",".join(
                            f"{100*v/size:.6f}" for v, size in zip(bounds, (w, h, w, h))))
    return specs


def rules():
    cards = json.loads((ROOT / "mod/locales/cards/catalog.json").read_text("utf8"))["cards"]
    layout = json.loads((JS / "EnglishPilot.json").read_text("utf8"))
    expected, actual = {}, {}
    for page, key in PAGES.items():
        card = cards[key]
        if card["page"] != page or card["file"] != "War of the Ring Second Edition.ai":
            raise ValueError(key)
        for field in card["fields"]:
            value = field.get("text") or (field["draft"] if field.get("reviewedBy") == "Codex" else "")
            expected[page, field["field"]] = value.split()
    for rule in layout:
        actual.setdefault((rule["page"], rule["field"]), []).extend(" ".join(rule["lines"]).split())
    if expected != actual:
        raise ValueError("Pilot layout differs from approved catalog fields")
    return layout


def run(folder, mode):
    baseline, work, result = (folder / name for name in ("Backup.ai", "Working.ai", "EnglishPilot-GC.ai"))
    verify = mode == "verify"
    if digest(baseline) != BASE or digest(work) != BASE or profiles(baseline):
        raise ValueError("Expected identical copies of the untagged RGB base")
    layout = rules()
    if verify:
        verified_hash = digest(result)
        if profiles(result) or required_fonts(result) != required_fonts(baseline):
            raise ValueError("Changed ICC profile or font set")
        if not compare(baseline, result, frame_regions(baseline, layout)):
            raise ValueError("Unexpected change outside the approved text areas")
    elif result.exists():
        raise FileExistsError(result)
    job = dict(source=(result if verify else work).as_posix(), output=result.as_posix(),
               rules=layout, verify=verify, save=mode == "save")
    if not check_fonts([baseline]):
        raise RuntimeError("Missing fonts")
    with TemporaryDirectory(dir=folder) as tmp:
        if verify:
            # Illustrator may already have the owner's pilot open. Work from
            # the verified bytes on disk and never close their document.
            isolated = Path(tmp) / (Path(tmp).name + ".ai")
            shutil.copyfile(result, isolated)
            if digest(isolated) != verified_hash:
                raise ValueError("Pilot changed during verification")
            job["source"] = isolated.as_posix()
        script = Path(tmp) / "pilot.jsx"
        script.write_text((JS / "EnglishPilot.jsx").read_text("utf8") +
                          "\nenglishPilot(" + json.dumps(job) + ");", "utf8")
        status = subprocess.check_output(["powershell.exe", "-NoProfile", "-NonInteractive",
                                          "-Command", export.COM],
                                         env={**os.environ, "WOTR_EXPORT_SCRIPT": str(script)}, encoding="utf8")
        if status.strip() != "OK":
            raise RuntimeError(status)
        if verify:
            export.run_export(isolated, Path(tmp), 110, PAGES)
            doc = pdfium.PdfDocument(isolated)
            try:
                for page in PAGES:
                    export.collect_png(Path(tmp) / str(page), folder / f"{result.stem}-{page}.png",
                                       doc.get_page_size(page-1))
            finally:
                doc.close()
    print(mode, "OK")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("mode", choices=["preview", "save", "verify"])
    args = parser.parse_args()
    run(args.folder.resolve(), args.mode)
