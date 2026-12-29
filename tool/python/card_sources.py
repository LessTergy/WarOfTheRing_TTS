# /// script
# requires-python = ">=3.11"
# dependencies = ["pypdfium2==5.13.0", "pillow==13.0.0", "pypdf==6.21.4"]
# ///
"""Create a local, verified source snapshot for English card recognition."""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
from contextlib import ExitStack, closing
from pathlib import Path
from tempfile import TemporaryDirectory

from PIL import Image, ImageStat

import build_atlases as atlas
from atlas_cache import digest, signature
from faction_tiles import TILE_KEYS, tile_sources

ROOT = atlas.ROOT
BUILD = atlas.OUTPUT / "with-promos"
OUTPUT = ROOT / "dist/card-sources"
LANGS = ("en", "ru")


def objects(parent):
    for obj in parent.get("ObjectStates", []) + parent.get("ContainedObjects", []):
        yield parent, obj
        yield from objects(obj)


def identities(save, labels):
    result = {}
    for parent, obj in objects(save):
        if "CardID" not in obj:
            continue
        number, guid = obj["CardID"], obj["GUID"]
        deck = guid if parent is save else parent["GUID"]
        key = f"{deck}/{guid}/{number}"
        if number in result or key not in labels or obj["Nickname"] != labels[key]:
            raise ValueError(f"Ambiguous or stale card: {key}")
        result[number] = key
    if set(result.values()) != labels.keys():
        raise ValueError("Missing card in save")
    return result


def bounds(size, grid, slot):
    width, height = size
    cols, rows = grid
    if min(cols, rows) <= 0 or not 0 <= slot < cols * rows - 1:
        raise ValueError(f"Invalid grid or hidden slot: {grid}, {slot}")
    y, x = divmod(slot, cols)
    # Round shared edges, since some EN images have fractional cell dimensions.
    return [round(x * width / cols), round(y * height / rows),
            round((x + 1) * width / cols), round((y + 1) * height / rows)]


def check_slots(path, name, grid, occupied):
    expected = (5, 2) if name == "fateOfErebor" else (9, 5)
    if tuple(grid) != expected:
        raise ValueError(f"Unexpected grid: {name} {grid}")
    cols, rows = grid
    with Image.open(path) as image:
        size = image.size
        image.draft("L", (cols * 40, rows * 70))
        sample = image.convert("L").resize((cols * 40, rows * 70))
    for slot in range(cols * rows - 1):
        x, y, right, bottom = bounds(sample.size, grid, slot)
        # Ignore JPEG bleed around empty cells. Reject ambiguous images for review.
        contrast = ImageStat.Stat(sample.crop((x + 2, y + 2, right - 2, bottom - 2))).stddev[0]
        if (slot in occupied and contrast < 10) or (slot not in occupied and contrast > 2):
            raise ValueError(f"Check occupancy of {path.name} slot {slot}: {contrast:.2f}")
    return size


def check_image(path, url):
    with path.open("rb") as stream:
        token = hashlib.file_digest(stream, "sha1").hexdigest()
    if token != url.rstrip("/").split("/")[-1].lower():
        raise ValueError(f"Texture does not match URL: {path}")


def tile_bindings(save, bindings, profile):
    tiles = {}
    for key, guid, field, *_ in bindings:
        if key not in TILE_KEYS:
            continue
        side = key.split(".")[1]
        obj, = [o for _, o in objects(save) if o.get("GUID") == guid]
        if (field != "CustomImage." + side or obj["Name"] != "Custom_Tile"
                or obj["CustomImage"][side] != profile[key] or key in tiles):
            raise ValueError(f"Wrong tile side: {key}")
        tiles[key] = guid
    if tiles.keys() != TILE_KEYS or len(set(tiles.values())) != 6 or any(
            tiles[k] != tiles[k.split(".")[0] + ".ImageURL"] for k in tiles):
        raise ValueError("Incomplete tile pairs")
    return tiles


def match_page(card, published):
    for field in ("id", "title", "file", "page", "png"):
        if card[field] != published[field]:
            raise ValueError(f"RU build disagrees on {field}: {card}")


def verify_export(files, targets):
    cache = atlas.read(BUILD / ".cache/build.json")
    recipe = atlas.export_recipe()
    for name, pages in targets.items():
        sha = files["ai/" + name]["sha256"]
        for page, png in pages.items():
            if cache.get(png.as_posix(), {}).get("source") != signature(sha, name, page, recipe):
                raise ValueError(f"Rebuild RU with promos before indexing: {name}, page {page}")


def index(stage, files, source, images, stack):
    def copy(path, rel):
        target = stage / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, target)
        files[rel] = dict(sha256=digest(target), size=target.stat().st_size)
        return target

    def read(rel):
        return atlas.read(copy(ROOT / rel, rel))

    pages = read("tool/python/atlas_pages.json")
    bindings = read("mod/locales/bindings.json")
    docs = {}
    for name in [*pages, atlas.FACTION_SOURCE]:
        if Path(name).name != name or not name.endswith(".ai"):
            raise ValueError(name)
        doc = stack.enter_context(closing(atlas.pdf.PdfDocument(copy(source / name, "ai/" + name))))
        if name in pages and len(doc) != len(pages[name]):
            raise ValueError(f"Unexpected artboard count: {name}")
        docs[name] = doc

    cards, tiles, promos = {}, {}, []
    for lang in LANGS:
        save = read(f"dist/{lang}/WarOfTheRing.json")
        profile = read(f"mod/locales/{lang}.json")
        urls = dict(profile)
        labels = {}
        for group in ("events", "cards"):
            for key, title in read(f"mod/locales/{group}/{lang}.json"):
                if "/" in key:
                    if key in labels:
                        raise ValueError(f"Duplicate key: {key}")
                    labels[key] = title
        keys = identities(save, labels)
        decks = atlas.catalog(save, profile, pages)
        guids = tile_bindings(save, bindings, urls)
        paths = {}
        for key in sorted(TILE_KEYS | {"atlas." + name for name in decks}):
            url = urls[key]
            rel = f"{lang}/{key}.jpg"
            if lang == "en":
                path, = images.glob("*" + url.rstrip("/").split("/")[-1] + "*")
            else:
                path = BUILD / (key.removeprefix("atlas.") + ".jpg")
            paths[key] = copy(path, rel)
            check_image(paths[key], url)
            files[rel]["url"] = url
        for key, guid in guids.items():
            tile = tiles.setdefault(key, dict(guid=guid))
            if tile["guid"] != guid:
                raise ValueError(key)
            tile[lang] = f"{lang}/{key}.jpg"

        targets = {}
        for name, deck in decks.items():
            key = "atlas." + name
            grid = deck["shape"]
            if lang == "ru":
                atlas.prepare_cards(name, deck, docs, True, targets)
                report = read(f"dist/atlases/ru/with-promos/{name}.json")
            size = check_slots(paths[key], name, grid, deck["cards"])
            for slot, card in deck["cards"].items():
                image = dict(path=f"{lang}/{key}.jpg", grid=grid, slot=slot,
                             box=bounds(size, grid, slot), title=card["title"])
                if lang == "ru":
                    match_page(card, report["slots"][str(slot)])
                if card["id"] is None:
                    promos.append(dict(file=card["file"], page=card["page"], ru=image,
                                       en=None, reason="empty EN slot 20"))
                    continue
                identity = keys[card["id"]]
                row = cards.setdefault(identity, dict(file=card["file"], page=card["page"]))
                if lang == "ru" and (row["en"]["slot"] != slot or row["en"]["path"][3:] != image["path"][3:]):
                    raise ValueError(f"EN/RU slot mismatch: {identity}")
                row[lang] = image
    sides = {Path(filename): i + 1 for i, filename in atlas.faction_sides(docs[atlas.FACTION_SOURCE])}
    targets[atlas.FACTION_SOURCE] = {page: Path("cards") / atlas.FACTION_DIR / path for path, page in sides.items()}
    verify_export(files, targets)
    for key, path in tile_sources(sides).items():
        tiles[key].update(file=atlas.FACTION_SOURCE, page=sides[path])
    if len(cards) != 243 or any("ru" not in row for row in cards.values()) or len(promos) != 2:
        raise ValueError("Incomplete card coverage")
    return dict(cards=cards, tiles=tiles, promos=promos)


def existing(root, data):
    # The revision records the first capture. Unrelated commits do not change the inputs.
    for path in root.glob("*/index.json"):
        previous = atlas.read(path)
        if previous | {"revision": data["revision"]} != data:
            continue
        if any(digest(path.parent / rel) != meta["sha256"] for rel, meta in data["files"].items()):
            raise ValueError(f"Damaged snapshot: {path.parent}")
        return path.parent
    return None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=os.environ.get("WOTR_AI_SOURCE", atlas.DEFAULT_SOURCE))
    parser.add_argument("--images", type=Path, required=True)
    args = parser.parse_args()
    OUTPUT.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=OUTPUT) as tmp:
        stage = Path(tmp) / "snapshot"
        files = {}
        with ExitStack() as stack:
            data = index(stage, files, args.source, args.images, stack)
        version = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
        report = stage / "index.json"
        report.write_text(json.dumps(dict(schema=1, revision=version, files=files, **data),
                                     ensure_ascii=False, sort_keys=True, indent=2), encoding="utf8")
        dest = existing(OUTPUT, atlas.read(report))
        if dest is None:
            dest = OUTPUT / digest(report)[:16]
            stage.rename(dest)
        print(f"243 cards, 12 tile sides, 2 RU-only promos. {dest / report.name}")


if __name__ == "__main__":
    main()
