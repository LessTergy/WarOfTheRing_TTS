"""Name individual Russian card images using printed Illustrator metadata."""
import ctypes
import re
from pathlib import Path

import pypdfium2 as pdf

EDITIONS = {
    "War of the Ring Second Edition.ai": "Base",
    "Lords of Middle-earth.ai": "LoME",
    "Warriors of Middle-earth.ai": "WoME",
    "Kings of Middle-earth.ai": "KoME",
    "The Fate of Erebor.ai": "TFoE",
}
# Match the existing folder names on the community drive.
COMMUNITY_FOLDERS = {
    "Base": "База", "LoME": "Владыки", "WoME": "Войны",
    "KoME": "Короли", "TFoE": "Судьба Эребора",
}
EVENTS = {
    "freeStrategy": "СС", "shadowStrategy": "ТС",
    "freeCharacters": "СГ", "shadowCharacters": "ТГ",
    "freeFactions": "СФ", "shadowFactions": "ТФ",
}
# Erebor replaces cards from several decks in one atlas, in artboard order.
EREBOR = ("СС", "СС", "СС", "СГ", "СП", "СП", "ТС", "ТС")


def prefix(atlas, page, total):
    if atlas == "fateOfErebor":
        return EREBOR[page - 1]
    if atlas == "companions":
        # The Shadow is numbered /3 in Base and KoME, /5 in LoME.
        return "ТП" if total in ("3", "5") else "СП"
    return EVENTS[atlas]


def battle_title(text, height):
    # The lower title shares its font with the heading and initiative numeral.
    # Isolate the middle band and retain spaces and manual line breaks.
    buf = ctypes.create_string_buffer(256)
    result = []
    for i in range(text.count_chars()):
        char = text.get_text_range(i, 1)
        if char.isspace():
            result.append(" ")
        elif .10 < text.get_charbox(i)[1] / height < .55:
            length = pdf.raw.FPDFText_GetFontInfo(text, i, buf, len(buf), None)
            if 0 < length <= len(buf) and buf.value.endswith(b"TrajanPro3Bold"):
                result.append(char)
    return " ".join("".join(result).split())


def card_path(atlas, card, footer, text, height):
    printed = re.search(r"(\d+)\*?/(\d+)|PROMO\s*(\d+)", footer)
    if not printed:
        raise ValueError(f"Missing card number: {card}")
    number, total, promo = printed.groups()
    code = prefix(atlas, card["page"], total)
    edition = EDITIONS[card["file"]]
    # The twelve WoME /6 cards have a single combat effect at the top.
    parts = [code, f"{int(number or promo):02d}", card["title"]]
    if code[1] in "СГ" and not (edition == "WoME" and total == "6"):
        battle = battle_title(text, height)
        if not re.search("[А-Яа-яЁё]", battle):
            raise ValueError(f"Missing combat title: {card}")
        parts.append(battle)
    if promo:
        parts.append("Промо")
    stem = re.sub(r"[\W_]+", "_", "_".join(parts)).strip("_")
    return Path("cards", edition, stem + ".png")


def export_community(cards, destination):
    """Publish only the current build's PNGs, never overwrite a previous export."""
    destination.mkdir()
    count = 0
    for source in sorted(cards.glob("*/*.png")):
        folder = destination / COMMUNITY_FOLDERS[source.parent.name]
        folder.mkdir(exist_ok=True)
        target = folder / source.name
        data = source.read_bytes()
        with target.open("xb") as stream:
            stream.write(data)
        if target.read_bytes() != data:
            raise OSError(f"PNG verification failed: {target}")
        count += 1
    print(f"Verified {count} PNGs in {destination}")
