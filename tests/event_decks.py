"""Run with Python and lupa 2.9 against a compiled TTS save."""
import json
import sys
from itertools import product
from pathlib import Path

from lupa.lua52 import LuaRuntime


save = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
objects = {item["GUID"]: item for item in save["ObjectStates"]}
panel = objects["6158a0"]["LuaScript"]
decks = ["ba06c3", "240819", "8c377e", "6508fd"]
# Replacement slots in the order FP character, FP strategy, Shadow character, Shadow strategy.
expansions = {
    "TFoE": [("54d1ce", [17]), ("4cd7e7", [4, 19, 22]), None, ("a3e82e", [20, 22])],
    "LoME": [("846b48", []), ("f8df2d", []), ("35ef06", [17]), ("b83789", [])],
    "WoME": [("cd7757", [15, 18, 19, 20, 21, 22]), None, ("a9fc55", [1]), ("8abdc7", [10, 11])],
    "KoME": [("0534ed", [23]), ("890b46", [8, 16, 19, 22, 24]), ("70fc9b", []),
             ("cc76b8", [1, 3, 5, 6, 18])],
}
# BotF p. 8. The three cards in play also leave their decks.
removed = [[1, 2, 3, 5, 13], [2, 21, 23], [7, 10, 13, 14, 15, 16, 17], [1, 11]]
played = [[], [], [21, 22], [5]]


def cards(guid):
    item = objects[guid]
    return item.get("ContainedObjects", [item])


def number(card):
    for tag in card["Description"].split(";"):
        if tag.startswith("#") and tag[1:].isdigit():
            return int(tag[1:])


# TFoE atlas order, checked against both editions in docs/asset-checks/2026-12-25/PDF.md.
# Keep this independent of the actual cards found in each replacement deck.
for slot, (source, original, target, replacement, n) in enumerate([
    ("240819", "8ce893", "4cd7e7", "9f2dc7", 19),
    ("240819", "fe4ed6", "4cd7e7", "61d830", 4),
    ("240819", "7b2a9c", "4cd7e7", "a52bdd", 22),
    ("ba06c3", "5451db", "54d1ce", "54d1ce", 17),
    ("af7f13", "af7f13", "de958e", "de958e", 6),
    ("78f279", "78f279", "f86853", "f86853", 1),
    ("6508fd", "e3deb5", "a3e82e", "43d713", 22),
    ("6508fd", "c55c62", "a3e82e", "5b8a08", 20),
]):
    assert [c["GUID"] for c in cards(source) if number(c) == n] == [original], (source, n)
    matches = [c for c in cards(target) if number(c) == n]
    assert [c["GUID"] for c in matches] == [replacement], (target, n)
    assert matches[0]["CardID"] == 201200 + slot, replacement
    assert "TFoE" in matches[0]["Description"].split(";"), replacement


def expected(enabled, index):
    current = cards(decks[index]).copy()
    for expansion, changes in expansions.items():
        if expansion not in enabled or not changes[index]:
            continue
        guid, slots = changes[index]
        incoming = cards(guid)
        if expansion == "KoME" and "TFoE" in enabled and index == 1:
            slots = set(slots) - {19, 22}
            incoming = [c for c in incoming if number(c) not in (19, 22)]
        current = [c for c in current if number(c) not in slots] + incoming
    positions = set()
    if "BotF" in enabled:
        slots = set(removed[index])
        if index == 3 and "WoME" in enabled:
            slots.remove(11)  # Great Winged Creatures replaces Rage before BotF.
        positions = {c["GUID"] for c in current if number(c) in played[index]}
        current = [c for c in current if number(c) not in slots and c["GUID"] not in positions]
    return sorted(c["GUID"] for c in current), positions


fixture = Path(__file__).with_name("event_decks.lua").read_text(encoding="utf-8")
for rename, *flags in product([True, False], repeat=7):
    enabled = {name for name, flag in zip([*expansions, "BotF", "HftR"], flags) if flag}
    lua = LuaRuntime()
    table = lua.execute(fixture)
    for guid, item in objects.items():
        name = item.get("Nickname", "")
        if rename and (guid in {"792f54", "e7073a"} or item["Name"].startswith("Deck")
                       or "Card;Event;" in item.get("Description", "")):
            name = ""
        table.add(guid, item["Name"], name, item.get("Description", ""))
        if item["Name"].startswith("Deck"):
            for c in cards(guid):
                table.insert(guid, c["GUID"], "same" if rename else c["Nickname"], c["Description"])
    table.run(save["LuaScript"], panel, *flags)
    on_table = set()
    for index, guid in enumerate(decks):
        wanted, positions = expected(enabled, index)
        on_table.update(positions)
        actual = sorted(c.guid for c in table.deck(guid).values())
        assert actual == wanted, (enabled, guid, "missing", set(wanted)-set(actual),
                                  "unexpected", set(actual)-set(wanted))
    assert set(table.played.keys()) == on_table, enabled
print("64 setup combinations passed twice, with original and substituted names")
