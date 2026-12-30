# /// script
# requires-python = ">=3.10"
# dependencies = ["pypdfium2==5.13.0", "pillow==13.0.0", "pypdf==6.21.4"]
# ///
"""Render Russian face atlases from PDF-compatible Illustrator artboards."""
import argparse
import json
import os
import re
import shutil
from contextlib import ExitStack
from pathlib import Path
from tempfile import TemporaryDirectory

import pypdfium2 as pdf
from PIL import Image

import card_corrections
import community_sync
import illustrator_export
from atlas_cache import AtlasCache, digest, signature
from card_png import FACTION_DIR, FACTION_SOURCE, card_path, export_community, faction_sides
from illustrator_export import export_pngs
from faction_tiles import tile_sources

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "dist/atlases/ru"
DEFAULT_SOURCE = Path(r"D:\STASETC\My Files\Projects\TTS\WotR TTS Localization\Illustrator Cards")
WOME = "Warriors of Middle-earth.ai"
PROMOS = {
    "freeFactions": (35, "Летите, глупцы!"),
    "shadowFactions": (36, "Посланник, а не носильщик"),
}


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def objects(value):
    if isinstance(value, dict):
        if "CardID" in value or "CustomDeck" in value:
            yield value
        for child in value.values():
            yield from objects(child)
    elif isinstance(value, list):
        for child in value:
            yield from objects(child)


def save_objects(parent):
    for obj in parent.get("ObjectStates", []) + parent.get("ContainedObjects", []):
        yield parent, obj
        yield from save_objects(obj)


def identities(save, labels):
    result = {}
    for parent, obj in save_objects(save):
        if "CardID" not in obj:
            continue
        number, guid = obj["CardID"], obj["GUID"]
        deck = guid if parent is save else parent["GUID"]
        key = f"{deck}/{guid}/{number}"
        if number in result or key not in labels:
            raise ValueError(f"Ambiguous or stale card: {key}")
        result[number] = key
    if set(result.values()) != labels.keys():
        raise ValueError("Missing card in save")
    return result


def card_labels(lang, load):
    labels = {}
    for group in ("events", "cards"):
        for key, title in load(f"mod/locales/{group}/{lang}.json"):
            if "/" not in key:
                continue
            if key in labels or not isinstance(title, str) or not title.strip():
                raise ValueError(f"Duplicate or invalid card title: {key}")
            labels[key] = title
    return labels


def catalog(save, profile, pages, labels):
    # Nickname is for TTS search. Printed titles are scoped to a specific card.
    keys = identities(save, labels)
    sources = {}
    for filename, ids in pages.items():
        for number, card_id in enumerate(ids, 1):
            if card_id is None:
                continue
            if card_id in sources:
                raise ValueError(f"Duplicate CardID {card_id} in atlas_pages.json")
            sources[card_id] = (filename, number)

    urls = {v: k.removeprefix("atlas.") for k, v in profile if k.startswith("atlas.")}
    atlases = {}
    items = list(objects(save))
    # Contained cards can carry obsolete deck keys. CardID refers to the parent deck.
    active = {str(card_id // 100) for card_id in sources}
    decks = {}
    for item in items:
        for key, deck in item.get("CustomDeck", {}).items():
            if key not in active:
                continue
            if key in decks and decks[key] != deck:
                raise ValueError(f"Conflicting CustomDeck definitions for {key}")
            decks[key] = deck
    for card in items:
        if "CardID" not in card:
            continue
        card_id = card["CardID"]
        deck_id, slot = divmod(card_id, 100)
        if card_id not in sources:
            raise ValueError(f"No artboard for CardID {card_id}")
        if str(deck_id) not in decks:
            raise ValueError(f"{card_id}: missing deck {deck_id}")
        deck = decks[str(deck_id)]
        url = deck["FaceURL"]
        if url not in urls:
            raise ValueError(f"{card_id}: unknown atlas URL. Recompile --lang ru")
        key = urls[url]
        shape = (deck["NumWidth"], deck["NumHeight"])
        entry = atlases.setdefault(key, dict(shape=shape, url=url, cards={}))
        if shape != entry["shape"] or slot >= shape[0] * shape[1] - 1 or slot in entry["cards"]:
            raise ValueError(f"{key}: inconsistent grid, reserved or duplicate slot {slot}")
        filename, page = sources.pop(card_id)
        entry["cards"][slot] = dict(id=card_id, title=labels[keys[card_id]], file=filename, page=page)
    if sources or not atlases:
        raise ValueError(f"Missing cards in RU save: {list(sources)}")
    return atlases, keys


def normalize(title):
    return re.sub("[^а-яa-z0-9]", "", title.lower().replace("ё", "е").replace("c", "с").replace("a", "а"))


def template_path(folder, name, url):
    local = folder / (name + ".jpg")
    if local.is_file():
        return local
    stem = re.sub("[^a-zA-Z0-9]", "", url)
    for ext in (".jpg", ".png"):
        path = folder / (stem + ext)
        if path.is_file():
            return path
    raise FileNotFoundError(f"No cached RU atlas for {name}. Supply --templates with {local.name}")


def png_path(doc, card, atlas):
    page = doc[card["page"] - 1]
    try:
        h = page.get_height()
        text = page.get_textpage()
        try:
            heading = text.get_text_bounded(bottom=h * 0.79)
            footer = text.get_text_bounded(top=h * 0.09)
            path = card_path(atlas, card, footer, text, h)
        finally:
            text.close()
        if normalize(card["title"]) not in normalize(heading):
            raise ValueError(f"Unexpected title for {card} in {heading!r}")
        # Treebeard has two different cards with identical Russian titles.
        expected = {210214: "PROMO 1", 210330: "WM 1/1"}.get(card["id"])
        if expected and expected not in footer:
            raise ValueError(f"Wrong Treebeard variant: {footer}")
        return path
    finally:
        page.close()


def prepare_cards(name, atlas, docs, promos, targets):
    cards = atlas["cards"]
    if promos and name in PROMOS:
        page, title = PROMOS[name]
        cols, rows = atlas["shape"]
        if 20 in cards or cols * rows <= 21:
            raise ValueError(f"{name}: slot 20 unavailable")
        cards[20] = dict(id=None, title=title, file=WOME, page=page)

    for card in cards.values():
        file, page = card["file"], card["page"]
        doc = docs[file]
        if file == card_corrections.BASE and page in card_corrections.CHECKS:
            # A patched proof cannot correct native Illustrator artwork.
            if not card_corrections.verified(doc, page - 1, page):
                raise ValueError(f"Correct the source text before native export: {file}, page {page}")
            card["proof"] = f"card-{card['id']}.pdf"
        path = png_path(doc, card, name)
        if page in targets.get(file, {}):
            raise ValueError(f"Duplicate artboard: {file}, page {page}")
        targets.setdefault(file, {})[page] = path
        card["png"] = path.as_posix()


def atlas_tile(png, size):
    # Fractional artboard origins change the white outer margin by 1–2 pixels.
    if all(abs(a - b) <= 2 for a, b in zip(png.size, size)):
        tile = Image.new("RGB", size, "white")
        tile.paste(png, (0, 0))
        return tile
    return png.resize(size, Image.Resampling.LANCZOS)


def save_jpeg(image, path, profile):
    image.save(path, quality=90, subsampling=0, progressive=True, optimize=True, icc_profile=profile)


def build_tiles(cache, stage, paths):
    # Illustrator exports untagged RGB PNGs. Embed the Windows sRGB profile without resampling.
    srgb = Path(os.environ["SystemRoot"]) / "System32/spool/drivers/color/sRGB Color Space Profile.icm"
    profile = srgb.read_bytes()
    recipe = signature(digest(srgb), digest(Path(__file__)), Image.__version__)
    rebuilt = 0
    for name, png in tile_sources(paths).items():
        jpg = Path(name + ".jpg")
        key = signature(recipe, name, cache.entries[png.as_posix()]["hash"])
        if cache.matches(jpg, key):
            continue
        source = stage / png if (stage / png).exists() else cache.dest / png
        with Image.open(source) as image:
            if image.mode != "RGB" or not 1.10 < image.width / image.height < 1.13:
                raise ValueError(f"Unexpected tile dimensions or mode: {source}")
            save_jpeg(image, stage / jpg, image.info.get("icc_profile") or profile)
        cache.entries[jpg.name] = dict(key=key)
        rebuilt += 1
    print(f"Rebuilt {rebuilt}/12 faction tile faces")


def build(name, atlas, templates, stage, cached=None):
    cols, rows = atlas["shape"]
    cards = atlas["cards"]
    # Keep the original hidden face in the last slot and all unused cells.
    source = template_path(templates, name, atlas["url"])
    with Image.open(source) as image:
        if image.width % cols or image.height % rows or image.mode != "RGB":
            raise ValueError(f"Unexpected template dimensions or mode: {source}")
        size = image.width // cols, image.height // rows
        if not 0.53 < size[0] / size[1] < 0.58:
            raise ValueError(f"Unexpected card proportions: {size}")
        for slot, card in sorted(cards.items()):
            path = stage / card["png"]
            if cached and not path.exists():
                path = cached / card["png"]
            with Image.open(path) as png, atlas_tile(png, size) as tile:
                image.paste(tile, (slot % cols * size[0], slot // cols * size[1]))
        save_jpeg(image, stage / f"{name}.jpg", image.info.get("icc_profile"))
    report = dict(grid=[cols, rows], tile=size, slots=cards)
    (stage / f"{name}.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf8")
    print(f"{name}: {len(cards)} cards, {cols}x{rows}, {size[0]}x{size[1]} px/card", flush=True)


def reuse_other_edition(cache, other, changed, stage):
    # Only the PNGs are interchangeable. Promo slots and templates belong to each edition.
    for file, pages in list(changed.items()):
        for number, path in list(pages.items()):
            entry = cache.entries[path.as_posix()]
            if other.matches(path, entry["key"]):
                (stage / path).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(other.dest / path, stage / path)
                entry["hash"] = other.lookup(path)["hash"]
                del pages[number]
        if not pages:
            del changed[file]


def export_recipe():
    return signature(digest(illustrator_export.SCRIPT), digest(Path(illustrator_export.__file__)),
                     digest(Path(__file__).with_name("atlas_cache.py")))


def assemble(cache, source, docs, targets, atlases, templates, stage, community=None,
             factions_only=False, other=None):
    paths = [path for pages in targets.values() for path in pages.values()]
    if len(set(paths)) != len(paths):
        raise ValueError("Duplicate output PNG path")
    changed = cache.changed_pages(source, docs, targets, export_recipe())
    if other and not cache.full:
        reuse_other_edition(cache, other, changed, stage)
    if changed:
        export_pngs(source, docs, changed, stage)
    for pages in changed.values():
        for path in pages.values():
            cache.entries[path.as_posix()]["hash"] = digest(stage / path)

    rebuilt = 0
    for name, atlas in atlases.items():
        for card in atlas["cards"].values():
            if "proof" in card:
                proof = Path(card["proof"])
                key = signature(cache.entries[card["png"]]["key"], digest(Path(card_corrections.__file__)))
                if not cache.matches(proof, key):
                    file = card["file"]
                    (stage / proof).write_bytes(card_corrections.export(source / file, docs[file], card["page"]))
                    cache.entries[proof.as_posix()] = dict(key=key)
        template = template_path(templates, name, atlas["url"])
        hashes = [cache.entries[c["png"]]["hash"] for _, c in sorted(atlas["cards"].items())]
        key = signature(atlas, hashes, digest(template), digest(Path(__file__)), Image.__version__)
        outputs = [Path(name + suffix) for suffix in (".jpg", ".json")]
        if all(cache.matches(path, key) for path in outputs):
            continue
        build(name, atlas, templates, stage, cache.dest)
        rebuilt += 1
        for path in outputs:
            cache.entries[path.as_posix()] = dict(key=key)

    if FACTION_SOURCE in targets:
        build_tiles(cache, stage, targets[FACTION_SOURCE].values())
    if community:
        for pages in targets.values():
            for path in pages.values():
                if not (stage / path).exists():
                    (stage / path).parent.mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(cache.dest / path, stage / path)
        export_community(stage / "cards", community, factions_only=factions_only)
    cache.publish(stage)
    print(f"Exported {sum(map(len, changed.values()))}/{sum(map(len, targets.values()))} PNGs, "
          f"rebuilt {rebuilt}/{len(atlases)} atlases")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("atlas", nargs="+", help="Atlas names without atlas. prefix, factionCards alone, or all")
    parser.add_argument("--source", type=Path, default=os.environ.get("WOTR_AI_SOURCE", DEFAULT_SOURCE))
    parser.add_argument("--save", type=Path, default=ROOT / "dist/ru/WarOfTheRing.json")
    parser.add_argument("--templates", type=Path)
    parser.add_argument("--full", action="store_true", help="Ignore cached exports for the selected cards")
    parser.add_argument("--promos", action="store_true", help="Stage WoME promo images in slot 20")
    publication = parser.add_mutually_exclusive_group()
    publication.add_argument("--community-dir", type=Path, help="Export PNGs to a new community folder")
    publication.add_argument("--sync-community", type=Path, nargs="?", const=community_sync.DRIVE_ROOT,
                             help="Sync selected PNGs under an existing Google Drive community root")
    parser.add_argument("--dry-run", action="store_true", help="Build locally and preview community sync")
    args = parser.parse_args()
    if args.dry_run and not args.sync_community:
        parser.error("--dry-run requires --sync-community")
    if args.sync_community:
        try:
            community_sync.destination(args.sync_community)
        except OSError as error:
            parser.error(str(error))
    if args.community_dir and args.community_dir.exists():
        parser.error("Choose a new --community-dir to preserve earlier exports")
    factions_only = args.atlas == ["factionCards"]
    pages = read(Path(__file__).with_name("atlas_pages.json"))
    atlases = {}
    if not factions_only:
        labels = card_labels("ru", lambda rel: read(ROOT / rel))
        atlases, _ = catalog(read(args.save), read(ROOT / "mod/locales/ru.json"), pages, labels)
    names = sorted(atlases) if args.atlas == ["all"] or factions_only else sorted(set(args.atlas))
    if not set(names) <= atlases.keys():
        parser.error("Choose all, factionCards or: " + ", ".join(sorted(atlases)))
    if args.promos and not factions_only and not PROMOS.keys() <= set(names):
        parser.error("--promos requires both freeFactions and shadowFactions")
    # Published faction faces may already contain the optional cards in slot 20.
    # Keep the original clean templates independent of the current play URLs.
    originals = read(Path(__file__).with_name("atlas_templates.json"))
    for name in names:
        atlases[name]["url"] = originals["atlas." + name]
    templates = args.templates
    if not templates:
        home = Path.home()
        for base in (home / "OneDrive/Документы", home / "OneDrive/Documents", home / "Documents"):
            templates = base / "My Games/Tabletop Simulator/Mods/Images"
            if templates.is_dir():
                break

    dest = OUTPUT / ("with-promos" if args.promos else "standard")
    dest.mkdir(parents=True, exist_ok=True)
    files = {c["file"] for name in names for c in atlases[name]["cards"].values()}
    with TemporaryDirectory(dir=dest) as tmp, ExitStack() as stack:
        stage = Path(tmp)
        targets = {}
        docs = {}
        if factions_only or args.atlas == ["all"]:
            doc = pdf.PdfDocument(args.source / FACTION_SOURCE)
            stack.callback(doc.close)
            docs[FACTION_SOURCE] = doc
            targets[FACTION_SOURCE] = {i + 1: Path("cards") / FACTION_DIR / filename
                                       for i, filename in faction_sides(doc)}
        for file in sorted(files):
            doc = pdf.PdfDocument(args.source / file)
            stack.callback(doc.close)
            if len(doc) != len(pages[file]):
                raise ValueError(f"Artboard count changed: {file}")
            docs[file] = doc
        for name in names:
            prepare_cards(name, atlases[name], docs, args.promos, targets)
        other = OUTPUT / ("standard" if args.promos else "with-promos")
        assemble(AtlasCache(dest, args.full), args.source, docs, targets,
                 {name: atlases[name] for name in names}, templates, stage,
                 args.community_dir, factions_only, AtlasCache(other))
    print(dest)
    if args.sync_community:
        selected = [path.relative_to("cards") for pages in targets.values() for path in pages.values()]
        community_sync.sync_community(dest / "cards", selected, args.sync_community, args.dry_run)


if __name__ == "__main__":
    main()
