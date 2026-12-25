"""Compare TTS placement calls for two compiled saves of the same edition."""
import json
import sys
from pathlib import Path

from lupa.lua52 import LuaRuntime


def placements(file, flat):
    save = json.loads(Path(file).read_text(encoding="utf-8"))
    panel = next(o for o in save["ObjectStates"] if o["GUID"] == "6158a0")
    lua = LuaRuntime()
    run = lua.execute(Path(__file__).with_suffix(".lua").read_text(encoding="utf-8"))
    calls = []
    run(save["LuaScript"], panel["LuaScript"], flat, lambda *args: calls.append(args))
    for name in ("Elf Regular", "Elf Elite", "Elf Leader", "Thranduil: King of the Woodland Realm",
                 "55e47b", "7318b5", "d39196", "492ce6", "42366d", "534719"):
        assert any(c[:2] == (name, "move") for c in calls), name
    return calls


for flat in (False, True):
    expected = placements(sys.argv[1], flat)
    actual = placements(sys.argv[2], flat)
    assert len(actual) == len(expected), (len(actual), len(expected))
    for before, after in zip(expected, actual):
        assert before == after, (flat, before, after)
    print(f"Flat settlements = {flat}: {len(actual)} placement calls match")
