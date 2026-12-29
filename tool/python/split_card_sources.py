# /// script
# requires-python = ">=3.11"
# dependencies = ["pypdfium2==5.13.0", "pillow==13.0.0", "pypdf==6.21.4"]
# ///
"""Extract native-resolution English PNGs from a B4 source snapshot."""
import argparse
import json
import re
from collections import defaultdict
from pathlib import Path
from tempfile import TemporaryDirectory

from PIL import Image, ImageChops

from card_sources import ROOT, bounds, digest


def export(snapshot, destination):
    index = snapshot / "index.json"
    data = json.loads(index.read_text(encoding="utf8"))
    if data["schema"] != 1 or digest(index)[:16] != snapshot.name:
        raise ValueError("Invalid source snapshot")
    groups = defaultdict(list)
    for key, card in data["cards"].items():
        face = card["en"]
        groups[face["path"]].append((key, face))
    for key, tile in data["tiles"].items():
        groups[tile["en"]].append((key, None))

    records = {}
    destination.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=destination.parent) as tmp:
        stage = Path(tmp) / "en"
        for rel, entries in groups.items():
            path = snapshot / rel
            if digest(path) != data["files"][rel]["sha256"]:
                raise ValueError(f"Changed source: {rel}")
            with Image.open(path) as image:
                used = set()
                for key, face in entries:
                    if face is None:
                        name = Path("tiles") / (key + ".png")
                        box = [0, 0, *image.size]
                    else:
                        slot = face["slot"]
                        card_id = int(key.split("/")[-1])
                        box = bounds(image.size, face["grid"], slot)
                        if slot in used or card_id % 100 != slot or box != face["box"]:
                            raise ValueError(f"Invalid slot: {key}")
                        used.add(slot)
                        title = re.sub(r"[^\w-]+", "_", face["title"]).strip("_")
                        name = Path(path.stem.removeprefix("atlas.")) / f"{slot:02}_{card_id}_{title}.png"
                    output = stage / name
                    output.parent.mkdir(parents=True, exist_ok=True)
                    with image.crop(box) as crop:
                        crop.save(output, compress_level=2, icc_profile=image.info.get("icc_profile"))
                        with Image.open(output) as saved:
                            if saved.size != crop.size or ImageChops.difference(crop, saved).getbbox():
                                raise ValueError(f"PNG differs from source: {name}")
                    records[key] = dict(path=name.as_posix(), source=rel, box=box, sha256=digest(output))
        manifest = dict(snapshot=snapshot.name, images=records, missing=data["promos"])
        report = stage / "index.json"
        report.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf8")
        if destination.exists():
            if digest(destination / report.name) != digest(report) or any(
                    digest(destination / r["path"]) != r["sha256"] for r in records.values()):
                raise ValueError(f"Working copy changed, refusing to overwrite: {destination}")
        else:
            stage.rename(destination)
    print(f"{len(records)} verified PNGs: {destination}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("snapshot", type=Path)
    args = parser.parse_args()
    export(args.snapshot, ROOT / "dist/card-work" / args.snapshot.name / "en")
