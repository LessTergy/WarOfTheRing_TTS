-- Observe the arguments passed to TTS by the compiled Global and Game Panel.
local function noop() end
local function run(fn)
    local thread = coroutine.create(fn)
    for frame = 1, 200 do
        assert(coroutine.resume(thread))
        if coroutine.status(thread) == "dead" then return end
    end
    error("Placement timed out")
end

return function(globalScript, panelScript, flat, record)
    local function object(id)
        local function place(p)
            record(id, "move", p.x or p[1], p.y or p[2], p.z or p[3])
        end
        return {
            setPosition = place, setPositionSmooth = place, setRotation = noop,
            setLock = noop, destruct = noop, putObject = noop, setLuaScript = noop,
            getDescription = function() return "" end, setDescription = noop,
            getLuaScript = noop, getTable = function() return {} end,
            clone = function(params)
                local p = params.position
                record(id, "clone", p.x or p[1], p.y or p[2], p.z or p[3])
                return object(id)
            end,
        }
    end
    local env = setmetatable({
        Color = {}, addHotkey = noop, printToAll = noop, log = noop,
        getObjectFromGUID = object,
    }, {__index = _G})
    env._G, env.Global = env, env
    assert(load(globalScript, "Global", "t", env))()
    env.startLuaCoroutine = function(_, name) run(env[name]) end
    env.SettlementsAreFlat = function() return flat end
    env.RemoveObjectFromGame, env.PositionUnit, env.SetTokenRotation = noop, noop, noop
    env.InitRegions()
    env.SetupTheFateOfErebor()
    env.CorruptHelmsDeep()

    local panel = setmetatable({self = {}}, {__index = env})
    assert(load(panelScript, "Game Panel", "t", panel))()
    local function template(_, config) return object(config.Name) end
    panel.GetUnitFromComponentBag, panel.GetCharacterFromComponentBag = template, template
    run(panel.SpawnArmies)
    run(panel.SpawnCharactersKings)
end
