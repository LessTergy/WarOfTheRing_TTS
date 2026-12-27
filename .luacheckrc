std = "lua52"
include_files = { "**/*.lua", "**/*.ttslua" }
max_line_length = false

-- TTS scripts export callbacks and state in their own object environment.
allow_defined = true
module = true
read_globals = {
    "Color", "Global", "JSON", "Physics", "Player", "Wait", "vector",
    "addHotkey", "broadcastToAll", "getAllObjects", "getObjectFromGUID", "log",
    "printToAll", "printToColor", "spawnObject", "startLuaCoroutine"
}
globals = { "self" }

-- Each include is checked separately from the TTS script that loads it.
files["mod/src/WarOfTheRing/Game_Panel.6158a0.lua"].read_globals = { "SpawnCharactersKings" }
files["mod/src/includes/FateOfEreborExpansionController.ttslua"].globals = { "Regions", "PoliticalTrack" }
