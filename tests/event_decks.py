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
for flags in product([True, False], repeat=6):
    enabled = {name for name, flag in zip([*expansions, "BotF", "HftR"], flags) if flag}
    lua = LuaRuntime()
    table = lua.execute(fixture)
    for guid, item in objects.items():
        table.add(guid, item["Name"], item.get("Nickname", ""), item.get("Description", ""))
        if item["Name"].startswith("Deck"):
            for c in cards(guid):
                table.insert(guid, c["GUID"], c["Nickname"], c["Description"])
    table.run(save["LuaScript"], panel, *flags)
    on_table = set()
    for index, guid in enumerate(decks):
        wanted, positions = expected(enabled, index)
        on_table.update(positions)
        actual = sorted(c.guid for c in table.deck(guid).values())
        assert actual == wanted, (enabled, guid, "missing", set(wanted)-set(actual),
                                  "unexpected", set(actual)-set(wanted))
    assert set(table.played.keys()) == on_table, enabled
print("64 setup combinations passed, including all four event decks and cards in play")
