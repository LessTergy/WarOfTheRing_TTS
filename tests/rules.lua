local panelId, shadowDiceArea = "6158a0", "9a38bc"
local characterDeck, cruelWeather = "8c377e", "4cd9f8"

local function find(objects, guid)
    for _, object in ipairs(objects) do
        if object.GUID == guid then return object end
    end
    error("Missing object " .. guid)
end

local function newTable(save)
    local objects, messages = {}, {}
    local api = {
        Color = {}, addHotkey = function() end, log = function() end,
        Player = {
            Red = { steam_name = "Red", color = {1, 0, 0} },
            Blue = { steam_name = "Blue", color = {0, 0, 1} },
            Green = {}, Yellow = {},
        },
        getObjectFromGUID = function(id) return objects[id] end,
        printToAll = function(text) table.insert(messages, text) end,
    }
    setmetatable(api, { __index = _G })

    local function loadObject(data, id)
        local object = { buttons = {} }
        function object.setPositionSmooth(position) object.position = position end
        function object.setRotationSmooth(rotation) object.rotation = rotation end
        function object.setScale(scale) object.scale = scale end
        local env = setmetatable({ self = object }, { __index = api })
        env._G = env
        objects[id] = object
        local description = data.Description
        function object.getGUID() return id end
        function object.getDescription() return description end
        function object.setDescription(value) description = value end
        function object.clearButtons() object.buttons = {} end
        function object.createButton(button) table.insert(object.buttons, button) end
        function object.getVar(key) return env[key] end
        function object.setVar(key, value) env[key] = value end
        function object.call(key, args) return env[key](args) end
        if id == "Global" then api.Global = object end
        assert(load(data.LuaScript, "@" .. id, "t", env))()
        return object
    end

    loadObject(save, "Global")
    return {
        global = api.Global, messages = messages, objects = objects,
        load = function(id) return loadObject(find(save.ObjectStates, id), id) end,
    }
end

local function advance(panel)
    local thread = coroutine.create(panel.getVar("ProcessNextStep"))
    local function resume(status)
        local ok, value = coroutine.resume(thread)
        assert(ok, value)
        assert(coroutine.status(thread) == status, "Unexpected ProcessNextStep timing")
    end
    resume("suspended")
    assert(#panel.buttons == 0, "Menu appeared before the first yield")
    resume("dead")
end

local function button(panel, label)
    local match
    for _, entry in ipairs(panel.buttons) do
        if entry.label == label then
            assert(not match, "Duplicate button " .. label)
            match = entry
        end
    end
    return assert(match, "Missing button " .. label)
end

local function beginMenu(game)
    local panel = game.load(panelId)
    panel.setVar("Phase", 0)
    panel.setVar("Turn", 0)
    panel.setVar("NextStep", "BeginMenu")
    advance(panel)
    local start = button(panel, "Begin the Journey")
    assert(start.function_owner == panel, "Wrong button owner")
    assert(start.click_function == "ClickBegin", "Unexpected handler " .. tostring(start.click_function))
    assert(game.global.getVar("ClickBegin") == nil, "Panel handler leaked into Global")
    start.function_owner.getVar(start.click_function)(panel, "Blue", false)
    advance(panel)
    assert(button(panel, "2-Player (1 vs 1)").click_function == "Choose1v1")
end

local function drawCard(game, save)
    local deck = find(save.ObjectStates, characterDeck)
    local top = find(deck.ContainedObjects, cruelWeather)
    local hand = {}
    game.objects[characterDeck] = {
        deal = function(count, player)
            assert(count == 1 and player == "Red")
            table.insert(hand, top.GUID)
        end,
    }
    game.load(panelId).call("DrawFromDeck", {
        deckid = characterDeck, player = "Red", count = 1, deckname = "Character Event",
    })
    assert(#hand == 1 and hand[1] == cruelWeather)
    assert(game.messages[1] == "Red player draws 1 Character Event card.")
end

local function playDie(game)
    local area = game.load(shadowDiceArea)
    local notes = ""
    local collision = { collision_object = {
        getName = function() return "Shadow Action Dice" end,
        getRotationValue = function() return "Eye" end,
        getGMNotes = function() return notes end,
        setGMNotes = function(value) notes = value end,
    } }
    game.global.setVar("Phase", 5)
    area.call("onCollisionEnter", collision)
    area.call("onCollisionEnter", collision)
    assert(notes == "Played;")
    assert(#game.messages == 1 and game.messages[1] == "\nShadow played: Eye Shadow Action Dice.")
end

return function(save, language)
    local function scenario(name, run)
        local title = "[" .. language .. "] " .. name
        local ok, err = xpcall(function() run(newTable(save), save) end, debug.traceback)
        if not ok then error("FAIL " .. title .. "\n" .. err, 0) end
        print("PASS " .. title)
    end
    scenario("Begin the Journey", beginMenu)
    scenario("Draw one Shadow character card", drawCard)
    scenario("Report the Eye once", playDie)
end
