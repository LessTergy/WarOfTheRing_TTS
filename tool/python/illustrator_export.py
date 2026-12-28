"""Read-only native Illustrator export for the Russian card builder on Windows."""
import json
import os
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

from PIL import Image

from illustrator_checks import check_fonts

SCRIPT = Path(__file__).resolve().parents[1] / "illustrator/ExportCardPngs.jsx"
COM = r"""
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$app = New-Object -ComObject Illustrator.Application
$app.DoJavaScript([IO.File]::ReadAllText($env:WOTR_EXPORT_SCRIPT))
"""


def run_export(source, folder, count, pages):
    job = dict(source=source.resolve().as_posix(), output=folder.resolve().as_posix(),
               count=count, pages=sorted(pages))
    script = folder / "export.jsx"
    script.write_text(SCRIPT.read_text(encoding="utf8") + "\nexportCardPngs(" + json.dumps(job) + ");",
                      encoding="utf8")
    print(f"Illustrator: {source.name}, {len(pages)} artboards, Type Optimized 300 ppi", flush=True)
    result = subprocess.run(["powershell.exe", "-NoProfile", "-NonInteractive", "-Command", COM],
                            env={**os.environ, "WOTR_EXPORT_SCRIPT": str(script.resolve())},
                            capture_output=True, encoding="utf8", errors="replace")
    if result.returncode or result.stdout.strip() != "OK":
        raise RuntimeError(f"Illustrator export failed for {source}: {result.stderr or result.stdout}")


def collect_png(folder, target, points):
    files = list(folder.rglob("*.png"))
    if len(files) != 1:
        raise ValueError(f"Expected one PNG for {target}, found {len(files)}")
    with Image.open(files[0]) as image:
        dpi = image.info.get("dpi", ())
        if (image.format != "PNG" or image.mode != "RGB" or len(dpi) != 2
                or any(abs(v - 300) > 0.1 for v in dpi)
                or any(abs(px - pt * 300 / 72) > 2 for px, pt in zip(image.size, points))):
            raise ValueError(f"Unexpected Illustrator PNG for {target}: {image.size}, {image.mode}, {dpi}")
        image.verify()
    target.parent.mkdir(parents=True, exist_ok=True)
    if target.exists():
        raise ValueError(f"Duplicate PNG: {target}")
    files[0].replace(target)


def export_pngs(source, docs, targets, stage):
    if not check_fonts([source / file for file in targets]):
        raise RuntimeError("Missing Illustrator fonts. Install the exact faces before export.")
    for file, pages in targets.items():
        doc = docs[file]
        with TemporaryDirectory(dir=stage) as tmp:
            folder = Path(tmp)
            run_export(source / file, folder, len(doc), pages)
            for number, path in pages.items():
                collect_png(folder / str(number), stage / path, doc.get_page_size(number - 1))
