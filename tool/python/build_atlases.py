# /// script
# requires-python = ">=3.10"
# dependencies = ["pypdfium2==5.13.0", "pillow==13.0.0", "pypdf==6.21.4"]
# ///
"""Render Russian face atlases from PDF-compatible Illustrator artboards."""
import argparse
import json
import re
from contextlib import ExitStack
from pathlib import Path
from tempfile import TemporaryDirectory

import pypdfium2 as pdf
from PIL import Image

import card_corrections
from card_png import card_path, export_community, render_factions

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "dist/atlases/ru"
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


def catalog(save, profile, pages):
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
        entry["cards"][slot] = dict(id=card_id, title=card["Nickname"], file=filename, page=page)
    if sources or not atlases:
        raise ValueError(f"Missing cards in RU save: {list(sources)}")
    return atlases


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


def render(doc, card, size, atlas):
    page = doc[0 if "proof" in card else card["page"] - 1]
    try:
        w, h = page.get_size()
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
        bitmap = page.render(scale=max(size[0] / w, size[1] / h))
        try:
            return bitmap.to_pil().resize(size, Image.Resampling.LANCZOS), path
        finally:
            bitmap.close()
    finally:
        page.close()


def build(name, atlas, docs, templates, stage, promos):
    cols, rows = atlas["shape"]
    cards = dict(atlas["cards"])
    if promos and name in PROMOS:
        page, title = PROMOS[name]
        if 20 in cards or cols * rows <= 21:
            raise ValueError(f"{name}: slot 20 unavailable")
        cards[20] = dict(id=None, title=title, file=WOME, page=page)

    # Keep the original hidden face in the last slot and all unused cells.
    source = template_path(templates, name, atlas["url"])
    with Image.open(source) as image:
        if image.width % cols or image.height % rows or image.mode != "RGB":
            raise ValueError(f"Unexpected template dimensions or mode: {source}")
        size = image.width // cols, image.height // rows
        if not 0.53 < size[0] / size[1] < 0.58:
            raise ValueError(f"Unexpected card proportions: {size}")
        for slot, card in sorted(cards.items()):
            tile, path = render(docs[card.get("proof", card["file"])], card, size, name)
            with tile:
                target = stage / path
                target.parent.mkdir(parents=True, exist_ok=True)
                with target.open("xb") as stream:
                    tile.save(stream, format="PNG", compress_level=3)
                card["png"] = path.as_posix()
                image.paste(tile, (slot % cols * size[0], slot // cols * size[1]))
        image.save(stage / f"{name}.jpg", quality=96, subsampling=0)
    report = dict(grid=[cols, rows], tile=size, slots=cards)
    (stage / f"{name}.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf8")
    print(f"{name}: {len(cards)} cards, {cols}x{rows}, {size[0]}x{size[1]} px/card", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("atlas", nargs="+", help="Atlas names without atlas. prefix, factionCards alone, or all")
    parser.add_argument("--source", type=Path, default=Path.home() / "OneDrive/Desktop/WotR Illustrator Cards")
    parser.add_argument("--save", type=Path, default=ROOT / "dist/ru/WarOfTheRing.json")
    parser.add_argument("--templates", type=Path)
    parser.add_argument("--promos", action="store_true", help="Stage WoME promo images in slot 20")
    parser.add_argument("--community-dir", type=Path, help="Export PNGs to a new community folder")
    args = parser.parse_args()
    if args.community_dir and args.community_dir.exists():
        parser.error("Choose a new --community-dir to preserve earlier exports")
    factions_only = args.atlas == ["factionCards"]
    pages = read(Path(__file__).with_name("atlas_pages.json"))
    atlases = {} if factions_only else catalog(read(args.save), read(ROOT / "mod/locales/ru.json"), pages)
    names = sorted(atlases) if args.atlas == ["all"] or factions_only else sorted(set(args.atlas))
    if not set(names) <= atlases.keys():
        parser.error("Choose all, factionCards or: " + ", ".join(sorted(atlases)))
    if args.promos and not PROMOS.keys() <= set(names):
        parser.error("--promos requires both freeFactions and shadowFactions")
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
        if factions_only or args.atlas == ["all"]:
            render_factions(args.source, Path(tmp) / "cards")
        docs = {}
        for file in sorted(files):
            doc = pdf.PdfDocument(args.source / file)
            stack.callback(doc.close)
            if len(doc) != len(pages[file]):
                raise ValueError(f"Artboard count changed: {file}")
            docs[file] = doc
        for name in names:
            for card in atlases[name]["cards"].values():
                file, page = card["file"], card["page"]
                if file == card_corrections.BASE and page in card_corrections.CHECKS:
                    proof = f"card-{card['id']}.pdf"
                    data = card_corrections.export(args.source / file, docs[file], page)
                    (Path(tmp) / proof).write_bytes(data)
                    docs[proof] = pdf.PdfDocument(data)
                    stack.callback(docs[proof].close)
                    card["proof"] = proof
            build(name, atlases[name], docs, templates, Path(tmp), args.promos)
        if args.community_dir:
            export_community(Path(tmp) / "cards", args.community_dir, factions_only=factions_only)
        for file in Path(tmp).rglob("*"):
            if file.is_file():
                target = dest / file.relative_to(tmp)
                target.parent.mkdir(parents=True, exist_ok=True)
                file.replace(target)
    print(dest)


if __name__ == "__main__":
    main()
