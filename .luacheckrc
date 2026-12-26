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
