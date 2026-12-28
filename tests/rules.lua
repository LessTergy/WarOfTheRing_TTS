local panelId, shadowDiceArea = "6158a0", "9a38bc"
local characterDeck, cruelWeather = "8c377e", "4cd9f8"
local companionBag, huntPool = "043c9c", "002387"
local setupPiles = { characterDeck, "6508fd", "ba06c3", "240819", companionBag, huntPool }
local trackMarkers = { "6b62ef", "abe1b3", "976dbc", "d0b340" }
local ringBearers, gandalf = "a456d0", "d760ee"
local shadowBox, freeBox, freeDiceArea = "9a56a5", "46d2fc", "028249"
local shadowDie = "1d42b1"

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
    local timers, frame, framesPerSecond = {}, 0, 60
    local function tick()
        frame = frame + 1
        for _, callback in ipairs(timers[frame] or {}) do callback() end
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
        Wait = { time = function(callback, seconds)
            local due = frame + math.ceil(seconds * framesPerSecond)
            timers[due] = timers[due] or {}
            table.insert(timers[due], callback)
        end },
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
    api.Wait.frames = function(callback, frames) api.Wait.time(callback, frames / framesPerSecond) end

    local function loadObject(data, id)
        local object = { buttons = {} }
        object.type = data.Name == "CardCustom" and "Card" or data.Name
        local name = data.Nickname
        function object.getName() return name end
        function object.setName(value) name = value end
        function object.getPosition()
            local t = data.Transform
            local p = object.position
            local x = p and (p.x or p[1]) or t.posX
            local y = p and (p.y or p[2]) or t.posY
            local z = p and (p.z or p[3]) or t.posZ
            return { x, y, z, x = x, y = y, z = z }
        end
        function object.setPositionSmooth(position)
            assert(position, "Missing position for " .. id)
            object.position = position
        end
        function object.setRotationSmooth(rotation) object.rotation = rotation end
        function object.getRotation()
            local r = object.rotation
            if r then return { x = r[1], y = r[2], z = r[3] } end
            local t = data.Transform
            return { x = t.rotX, y = t.rotY, z = t.rotZ }
        end
        object.setRotation = object.setRotationSmooth
        object.setPosition = object.setPositionSmooth
        function object.setScale(scale) object.scale = scale end
        local env = setmetatable({ self = object }, { __index = api })
        env._G = env
        objects[id] = object
        local description = data.Description
        local notes = data.GMNotes
        function object.getGMNotes() return notes end
        function object.setGMNotes(value) notes = value end
        function object.getGUID() return id end
        function object.getDescription() return description end
        function object.setDescription(value) description = value end
        function object.clearButtons() object.buttons = {} end
        function object.createButton(button) table.insert(object.buttons, button) end
        function object.getVar(key) return env[key] end
        function object.setVar(key, value) env[key] = value end
        object.getTable = object.getVar
        object.setTable = object.setVar
        function object.call(key, args) return env[key](args) end
        if id == "Global" then api.Global = object end
        assert(load(data.LuaScript or "", "@" .. id, "t", env))()
        return object
    end

    loadObject(save, "Global")
    for _, id in ipairs({"63b83a", "822861"}) do
        local zone = loadObject(find(save.ObjectStates, id), id)
        function zone.getObjects() return {} end
    end
    return {
        global = api.Global, messages = messages, objects = objects,
        steps = steps, tick = tick, threads = threads, physics = api.Physics,
        wait = function(seconds)
            for _ = 1, seconds * framesPerSecond do tick() end
        end,
        load = function(id) return loadObject(find(save.ObjectStates, id), id) end,
        spawn = function(data) return loadObject(data, data.GUID) end,
    }
end

local function advance(panel, previous)
    local thread = coroutine.create(panel.getVar("ProcessNextStep"))
    assert(resume(thread), "ProcessNextStep did not yield")
    if previous then
        assert(panel.buttons == previous, "Menu replaced before the first yield")
    else
        assert(#panel.buttons == 0, "Menu appeared before the first yield")
    end
    assert(not resume(thread), "ProcessNextStep did not finish")
end

local russian
local captions = {
    Apply = "Применить", Cancel = "Отмена", Always = "Всегда", Once = "Один раз", Never = "Никогда",
    ["Phase 2) Fellowship Phase"] = "Фаза 2. Братство",
    ["Perform Phase 1:\nRecover Action Dice and\nDraw Event Cards."] = "Выполнить фазу 1\nСобрать кубики\nи раздать карты",
    ["Perform Phase 4:\nRoll Action Dice."] = "Выполнить фазу 4\nБросить кубики",
    ["Draw\nCharacter\nEvent\nCard"] = "Взять из\nгероич.\nколоды",
    ["Draw\nStrategy\nEvent\nCard"] = "Взять из\nстратег.\nколоды",
    ["Move Nazgul and Minions (Shadow Token)"] = "Передвинуть назгулов и прислужников",
    ["Advance a Shadow Nation on the\nPolitical Track (Shadow Token)"] = "Продвинуть народ Тьмы\nпо шкале политики",
    ["Basic Scripts:"] = "Базовый режим", ["Gather Action Dice"] = "Собрать кубики",
    ["Roll Action Dice"] = "Бросить кубики", ["Gathering Action Dice"] = "Сбор кубиков",
    ["Rolling Action Dice"] = "Бросок кубиков",
    ["Full Scripted Turns"] = "Полный режим", ["Basic Scripts Only"] = "Базовый режим",
    ["Continue"] = "Далее", ["Included: New Cities"] = "Вкл. Новые города",
    ["Gimli: Son of Gloin"] = "Гимли — Сын Глоина", ["Gimli: Dwarven Lord*"] = "Гимли — Владыка гномов*",
}

local function button(panel, label)
    if russian then label = captions[label] or label:gsub("^Start Turn ", "Ход "):gsub("^Round: ", "Раунд ") end
    local match
    for _, entry in ipairs(panel.buttons) do
        if entry.label == label then
            assert(not match, "Duplicate button " .. label)
            match = entry
        end
    end
    return assert(match, "Missing button " .. label)
end

local function beginMenu(game, labels)
    local panel = game.load(panelId)
    panel.setVar("Phase", 0)
    panel.setVar("Turn", 0)
    panel.setVar("NextStep", "BeginMenu")
    advance(panel)
    local players = panel.getVar("Player")
    players.Blue.steam_name = nil
    panel.call("CreateBeginMenu")
    button(panel, labels.empty)
    players.Blue.steam_name = 'Игрок "Б" %1'
    panel.call("CreateBeginMenu")
    button(panel, labels.blue .. players.Blue.steam_name)
    local start = button(panel, labels.begin)
    assert(start.tooltip == labels.hint)
    assert(start.function_owner == panel, "Wrong button owner")
    assert(start.click_function == "ClickBegin", "Unexpected handler " .. tostring(start.click_function))
    assert(game.global.getVar("ClickBegin") == nil, "Panel handler leaked into Global")
    start.function_owner.getVar(start.click_function)(panel, "Blue", false)
    advance(panel)
    button(panel, labels.title)
    local duel = button(panel, labels["1v1"])
    assert(duel.function_owner == panel and duel.click_function == "Choose1v1")
    local previous = panel.buttons
    duel.function_owner.getVar(duel.click_function)()
    advance(panel, previous)
    assert(panel.buttons ~= previous)
    assert(button(panel, labels.next).click_function == "Continue")
end

local function click(panel, label, handler, color)
    local entry = button(panel, label)
    assert(entry.function_owner == panel and entry.click_function == handler, label)
    entry.function_owner.getVar(handler)(panel, color or "Blue", false)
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
    assert(panel.getDescription() == "Panel;Round:" .. round .. ";Phase:0;Turn:" .. turn .. ";Step:StartTurn;Versus:1v1;")
    assert(button(panel, "Start Turn " .. turn).click_function == "StartTurn")
end

local function setupMenu(game)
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
    return panel
end

local function fullScripts(game)
    local panel = setupMenu(game)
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
    for phase = 2, 6 do
        assert(panel.getVar("Step") == "Phase" .. phase)
        assert(panel.getDescription():find("Step:Phase" .. phase .. ";Versus:1v1;", 1, true))
        click(panel, "Continue", "Continue")
        local expected = phase == 6 and "EndTurn" or "Phase" .. (phase + 1)
        assert(panel.getVar("NextStep") == expected and panel.getVar("Step") == "")
        game.wait(0.1)
    end
    expectSteps(game, "SetupCompleteMenu,StartTurn,Phase1,Phase2,Phase3,Phase4,Phase5,Phase6,EndTurn,StartTurn")
    expectTurn(game, panel, 2, 2)
end

local function endTurn(game)
    -- Phase is saved before the next phase handler updates it. Use distinct counters.
    local description = "Panel;Round:4;Phase:5;Turn:3;Step:Phase6;"
    local panel = restore(game, description)
    assert(panel.getVar("Phase") == 5 and panel.getVar("Turn") == 3)
    expectSteps(game, "Phase6")
    assert(panel.getDescription() == description .. "Versus:1v1;" and panel.getVar("Step") == "Phase6")
    assert(game.global.getVar("Phase") == 6)
    click(panel, "Continue", "Continue")
    expectSteps(game, "Phase6,EndTurn,StartTurn")
    expectTurn(game, panel, 5, 4)
end

local function basicScripts(game)
    local panel = setupMenu(game)
    click(panel, "Basic Scripts Only", "BasicScripts")
    expectSteps(game, "SetupCompleteMenu,BasicMenu")
    button(panel, "Basic Scripts:")
end

local function expectBasicMenu(panel, round)
    assert(panel.getDescription() == "Panel;Round:" .. round .. ";Phase:0;Turn:0;Step:BasicMenu;Versus:1v1;")
    button(panel, "Basic Scripts:")
    button(panel, "Round: " .. round)
    assert(button(panel, "Gather Action Dice").click_function == "BasicGatherActionDice")
    assert(button(panel, "Roll Action Dice").click_function == "BasicRollActionDice")
end

local function basicPanel(game, description)
    local panel = restore(game, description or "Panel;Round:1;Phase:0;Turn:0;Step:BasicMenu;")
    expectSteps(game, "BasicMenu")
    return panel
end

local function basicRound(game)
    local panel = basicPanel(game)
    expectBasicMenu(panel, 1)
    local function change(label, handler, round)
        click(panel, label, handler)
        for _ = 1, 5 do game.tick() end
        expectBasicMenu(panel, round)
    end
    change("+", "IncRound", 2)
    change("-", "DecRound", 1)
    change("-", "DecRound", 1)
end

local function loadDice(game, save)
    game.load(shadowBox)
    game.load(freeBox)
    game.load(shadowDiceArea)
    game.load(freeDiceArea)
    for _, data in ipairs(save.ObjectStates) do
        if (data.Description or ""):match("^Dice;Action;%a+;%d+of%d+;") then
            game.load(data.GUID)
        end
    end
end

local function basicDice(game, save, gather)
    loadDice(game, save)
    local box = game.objects[shadowBox].getPosition()
    local die = game.objects[shadowDie]
    function die.getRotationValue() return "Event Action" end
    function die.getValue() return 2 end
    local rolls = 0
    function die.randomize()
        rolls = rolls + 1
        die.resting = rolls % 2 == 0
    end
    game.physics.cast = function(params)
        if params.origin.x == box.x and params.origin.z == box.z then
            return { { hit_object = die } }
        end
        return {}
    end
    local panel = basicPanel(game)
    local round = 1
    for attempt = 1, 2 do
        die.position = nil
        if gather then
            click(panel, "Gather Action Dice", "BasicGatherActionDice")
            button(panel, "Gathering Action Dice")
            round = round + 1
        else
            click(panel, "Roll Action Dice", "BasicRollActionDice")
            button(panel, "Rolling Action Dice")
        end
        game.wait(2)
        assert(die.position, "Die was not moved")
        if not gather then assert(rolls == 2 * attempt and die.resting, "Die was not rolled") end
        expectSteps(game, "BasicMenu" .. string.rep(",BasicMenu", attempt))
        expectBasicMenu(panel, round)
    end
    local reloaded = basicPanel(newTable(save), panel.getDescription())
    expectBasicMenu(reloaded, round)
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
    assert(game.messages[1] == (russian and "Игрок (красный) берёт 1 карту героического события." or "Red player draws 1 Character Event card."))
end

local function playDie(game)
    local area = game.load(shadowDiceArea)
    local notes = ""
    local collision = { collision_object = {
        getName = function() return "custom" end,
        getDescription = function() return "Dice;Action;Shadow;1of10;" end,
        getRotationValue = function() return "Eye" end,
        getGMNotes = function() return notes end,
        setGMNotes = function(value) notes = value end,
    } }
    game.global.setVar("Phase", 5)
    area.call("onCollisionEnter", collision)
    area.call("onCollisionEnter", collision)
    assert(notes == "Played;")
    assert(#game.messages == 1 and game.messages[1] == (russian and "\nТьма использует — Око custom." or "\nShadow played: Eye custom."))
end

local function gatherCompanions(game)
    local panel = game.load(panelId)
    local bag = game.load("416864")
    local ids = game.global.call("GetIDs").CompanionCards
    local cards, contents, taken = {}, {}, {}
    for _, id in ipairs(ids) do
        local card = game.load(id)
        function card.setLock(value) card.locked = value end
    end
    game.physics.cast = function() return {} end
    local frame = 0
    function bag.putObject(card)
        assert(frame == 1, "Companions should enter together after flipping")
        cards[card.getGUID()] = card
    end
    function bag.getObjects() return contents end
    function bag.takeObject(params)
        assert(frame >= 6, "Pulled a card before the whole group arrived")
        local card = assert(cards[params.guid])
        cards[params.guid] = nil
        table.insert(taken, params.guid)
        card.setPosition({params.position[1], 1, params.position[3]})
        return card
    end
    local setup = coroutine.create(panel.getVar("SetupCompanionsStep"))
    while resume(setup) do
        frame = frame + 1
        assert(frame < 40, "Unexpected delay during Fellowship setup")
        if frame == 3 or frame == 6 then
            for id in pairs(cards) do
                if (id == ids[1]) == (frame == 6) then table.insert(contents, {guid = id}) end
            end
        end
    end
    assert(#taken == #ids and taken[#taken] == gandalf)
    assert(game.objects[ringBearers].locked and panel.getVar("NextStep") == "SetupCompleteMenu")
end

local botf = dofile("tests/botf.lua")
local handLimits = dofile("tests/hand_limits.lua")
local hunt = dofile("tests/hunt.lua")

return function(save, language)
    russian = language == "ru"
    local failures = 0
    local function scenario(name, run)
        local title = "[" .. language .. "] " .. name
        local ok, err = xpcall(function() run(newTable(save), save) end, debug.traceback)
        if ok then
            print("PASS " .. title)
        else
            failures = failures + 1
            print("FAIL " .. title .. "\n" .. err)
        end
    end
    local labels = language == "ru" and {
        begin = "В путь!", hint = "Начать подготовку к игре с помощью скриптов.",
        empty = "Свободные народы (игрок 2) — займите синее место", blue = "Свободные народы (игрок 2) — ",
        title = "Сколько игроков?", next = "Далее (1v1)", On = "Звук вкл.", Off = "Звук выкл.",
        ["1v1"] = "2 игрока (1 на 1)", ["1v1Compact"] = "2 игрока (компактно)",
        ["1v2"] = "3 игрока (1 на 2)", ["2v2"] = "4 игрока (2 на 2)",
    } or {
        begin = "Begin the Journey", hint = "Start setting up the game with Scripted assistance.",
        empty = "Free Peoples (Player 2): Choose blue seat", blue = "Free Peoples (Player 2): ",
        title = "How Many Players?", next = "Continue (1v1)", On = "Sound Effects: ON", Off = "Sound Effects: OFF",
        ["1v1"] = "2-Player (1 vs 1)", ["1v1Compact"] = "2-Player (Compact Mode)",
        ["1v2"] = "3-Player (1 vs 2)", ["2v2"] = "4-Player (2 vs 2)",
    }
    scenario("Begin the Journey", function(game) beginMenu(game, labels) end)
    scenario("Gather companions together and place the guide last", gatherCompanions)
    scenario("Full Scripts and manual Continue", fullScripts)
    scenario("Restore victory check and end turn once", endTurn)
    scenario("Draw one Shadow character card", drawCard)
    scenario("Draw announcements: card forms and recipient", function(game)
        local panel = game.load(panelId)
        local tint = panel.getVar("Player").Red.color
        local dealt, message = 0
        game.objects[characterDeck] = {deal = function(count, player)
            assert(player == "Red")
            dealt = dealt + count
        end}
        panel.setVar("printToAll", function(text, color)
            assert(color == tint)
            message = text
        end)
        for _, case in ipairs({{0, "карт"}, {1, "карту"}, {2, "карты"}, {5, "карт"}, {11, "карт"}, {21, "карту"}}) do
            local count = case[1]
            dealt, message = 0, nil
            panel.call("DrawFromDeck", {deckid = characterDeck, player = "Red", count = count, deckname = "Strategy Event"})
            local expected = russian and ("Игрок (красный) берёт " .. count .. " " .. case[2] .. (case[2] == "карту" and " стратегического события." or " стратегических событий."))
                or ("Red player draws " .. count .. " Strategy Event " .. (count == 1 and "card." or "cards."))
            assert(dealt == count and message == expected, message)
        end
    end)
    scenario("Report the Eye once", playDie)
    scenario("Basic Scripts Only opens BasicMenu", basicScripts)
    scenario("Basic round controls stop at one", basicRound)
    scenario("Gather returns to BasicMenu", function(game, data) basicDice(game, data, true) end)
    scenario("Missing base dice: report both indices and finish gathering", function(game, data)
        loadDice(game, data)
        game.physics.cast = function() return {} end
        local panel = basicPanel(game)
        local ids = game.global.call("GetIDs")
        for _, id in ipairs({ids.FreePeoplesActionDice[2], ids.ShadowActionDice[4]}) do
            assert(game.objects[id])
            game.objects[id] = nil
        end
        local warnings = {}
        panel.setVar("print", function(message) table.insert(warnings, message) end)
        click(panel, "Gather Action Dice", "BasicGatherActionDice")
        game.wait(3)
        expectBasicMenu(panel, 2)
        assert(#warnings == 2, table.concat(warnings, " "))
        assert(warnings[1]:find(russian and "Свободных народов №2" or "Free Peoples Action Dice #2", 1, true))
        assert(warnings[2]:find(russian and "Тьмы №4" or "Shadow Action Dice #4", 1, true))
    end)
    scenario("Roll returns to BasicMenu", function(game, data) basicDice(game, data, false) end)
    local helpers = { newTable = newTable, panelId = panelId, find = find, button = button, click = click, restore = restore,
        loadDice = loadDice, ringBearers = ringBearers, gandalf = gandalf, companionBag = companionBag }
    helpers.labels = labels
    helpers.ru = russian
    dofile("tests/ring_bearers.lua")(scenario, helpers)
    dofile("tests/card_actions.lua")(scenario, helpers)
    dofile("tests/character_roles.lua")(scenario, helpers)
    dofile("tests/panel_setup.lua")(scenario, helpers)
    botf(scenario, helpers)
    handLimits(scenario, helpers)
    hunt(scenario, helpers)
    dofile("tests/combat.lua")(scenario, helpers)
    dofile("tests/expansion_setup.lua")(scenario, helpers)
    dofile("tests/expansion_rewards.lua")(scenario, helpers)
    dofile("tests/victory.lua")(scenario, helpers)
    dofile("tests/preferences.lua")(scenario, helpers)
    return failures
end
