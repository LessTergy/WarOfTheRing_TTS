local panelId, shadowDiceArea = "6158a0", "9a38bc"
local characterDeck, cruelWeather = "8c377e", "4cd9f8"
local companionBag, huntPool = "043c9c", "002387"
local setupPiles = { characterDeck, "6508fd", "ba06c3", "240819", companionBag, huntPool }
local trackMarkers = { "6b62ef", "abe1b3", "976dbc", "d0b340" }
local ringBearers, gandalf = "a456d0", "d760ee"

local function find(objects, guid)
    for _, object in ipairs(objects) do
        if object.GUID == guid then return object end
    end
    error("Missing object " .. guid)
end

local function resume(thread)
    local ok, value = coroutine.resume(thread)
    assert(ok, value)
    return coroutine.status(thread) ~= "dead"
end

local function newTable(save)
    local objects, messages = {}, {}
    local threads, steps = {}, {}
    local function tick()
        -- Resume pending children before MainCoroutine polls the panel again.
        for i = #threads, 1, -1 do
            if not resume(threads[i]) then table.remove(threads, i) end
        end
    end
    local api = {
        Color = {}, addHotkey = function() end, log = function() end,
        Player = {
            Red = { steam_name = "Red", color = {1, 0, 0} },
            Blue = { steam_name = "Blue", color = {0, 0, 1} },
            Green = {}, Yellow = {}, White = { seated = false },
        },
        Physics = {},
        startLuaCoroutine = function(owner, name)
            if name == "ProcessNextStep" then table.insert(steps, owner.getVar("NextStep")) end
            local thread = coroutine.create(owner.getVar(name))
            if resume(thread) then table.insert(threads, thread) end
        end,
        getAllObjects = function()
            local result = {}
            for id, object in pairs(objects) do
                if id ~= "Global" then table.insert(result, object) end
            end
            return result
        end,
        getObjectFromGUID = function(id) return objects[id] end,
        printToAll = function(text) table.insert(messages, text) end,
    }
    setmetatable(api, { __index = _G })
    api.broadcastToAll = api.printToAll

    local function loadObject(data, id)
        local object = { buttons = {} }
        object.type = data.Name == "CardCustom" and "Card" or data.Name
        function object.getName() return data.Nickname end
        function object.getPosition()
            local t = data.Transform
            return object.position or { x = t.posX, y = t.posY, z = t.posZ }
        end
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
        assert(load(data.LuaScript or "", "@" .. id, "t", env))()
        return object
    end

    loadObject(save, "Global")
    return {
        global = api.Global, messages = messages, objects = objects,
        steps = steps, tick = tick, threads = threads, physics = api.Physics,
        load = function(id) return loadObject(find(save.ObjectStates, id), id) end,
    }
end

local function advance(panel)
    local thread = coroutine.create(panel.getVar("ProcessNextStep"))
    assert(resume(thread), "ProcessNextStep did not yield")
    assert(#panel.buttons == 0, "Menu appeared before the first yield")
    assert(not resume(thread), "ProcessNextStep did not finish")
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

local function click(panel, label, handler)
    local entry = button(panel, label)
    assert(entry.function_owner == panel and entry.click_function == handler, label)
    entry.function_owner.getVar(handler)(panel, "Blue", false)
end

local function restore(game, description)
    game.load(game.global.getVar("SoundCubeID"))
    for _, id in ipairs(trackMarkers) do game.load(id) end
    local panel = game.load(panelId)
    panel.setDescription(description)
    panel.call("onLoad")
    assert(panel.getVar("NextStep") == description:match("Step:(.-);"))
    return panel
end

local function expectSteps(game, expected)
    -- Include idle frames to catch duplicate dispatch while waiting for input.
    for _ = 1, 5 do game.tick() end
    local actual = table.concat(game.steps, ",")
    assert(actual == expected, "Expected " .. expected .. ", got " .. actual)
    assert(#game.threads == 1, "Expected only MainCoroutine to remain active")
end

local function expectTurn(game, panel, round, turn)
    assert(game.global.getVar("Round") == round and game.global.getVar("Turn") == turn)
    assert(game.global.getVar("Phase") == 0)
    assert(panel.getDescription() == "Panel;Round:" .. round .. ";Phase:0;Turn:" .. turn .. ";Step:StartTurn;")
    assert(button(panel, "Start Turn " .. turn).click_function == "StartTurn")
end

local function fullScripts(game)
    for _, id in ipairs(setupPiles) do
        local pile = game.load(id)
        function pile.shuffle()
            assert(not pile.shuffled, "Repeated shuffle " .. id)
            pile.shuffled = true
        end
    end
    game.load(ringBearers)
    local guide = game.load(gandalf)
    game.physics.cast = function(params)
        assert(params.type == 3, "Unexpected search for a missing deck")
        return { { hit_object = guide } }
    end
    local panel = restore(game, "Panel;Round:0;Phase:0;Turn:0;Step:SetupCompleteMenu;")
    expectSteps(game, "SetupCompleteMenu")
    for _, id in ipairs(setupPiles) do assert(game.objects[id].shuffled, id) end
    click(panel, "Full Scripted Turns", "FullScripts")
    expectSteps(game, "SetupCompleteMenu,StartTurn")
    expectTurn(game, panel, 1, 1)
    click(panel, "Start Turn 1", "StartTurn")
    expectSteps(game, "SetupCompleteMenu,StartTurn,Phase1")
    assert(game.global.getVar("Phase") == 1)
    -- Decks deliberately have no deal method. Manual Continue must skip the draw.
    click(panel, "Continue", "Continue")
    expectSteps(game, "SetupCompleteMenu,StartTurn,Phase1,Phase2")
    assert(game.global.getVar("Phase") == 2)
    button(panel, "Phase 2) Fellowship Phase")
end

local function endTurn(game)
    -- Phase is saved before the next phase handler updates it. Use distinct counters.
    local description = "Panel;Round:4;Phase:5;Turn:3;Step:Phase6;"
    local panel = restore(game, description)
    assert(panel.getVar("Phase") == "5" and panel.getVar("Turn") == "3")
    expectSteps(game, "Phase6")
    assert(panel.getDescription() == description and panel.getVar("Step") == "Phase6")
    assert(game.global.getVar("Phase") == 6)
    click(panel, "Continue", "Continue")
    expectSteps(game, "Phase6,EndTurn,StartTurn")
    expectTurn(game, panel, 5, 4)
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
    scenario("Full Scripts and manual Continue", fullScripts)
    scenario("Restore victory check and end turn once", endTurn)
    scenario("Draw one Shadow character card", drawCard)
    scenario("Report the Eye once", playDie)
end
