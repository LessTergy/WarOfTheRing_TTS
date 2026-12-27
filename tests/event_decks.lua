-- Model the table and containers used by the compiled event setup functions.
local objects, played = {}, {}
local merging = {}
local function noop() end

local function add(guid, kind, name, description)
    local obj = {
        type = kind == "DeckCustom" and "Deck" or kind,
        guid = guid, name = name, description = description, contents = {},
        getGUID = function() return guid end,
        getName = function() return name end,
        getDescription = function() return description end,
        getPosition = noop, setPosition = noop, setRotation = noop,
        setPositionSmooth = noop, setRotationSmooth = noop, shuffle = noop,
    }
    objects[guid] = obj
    function obj.getObjects() return obj.contents end
    function obj.takeObject(params)
        for i, card in ipairs(obj.contents) do
            if card.guid == params.guid then
                table.remove(obj.contents, i)
                local taken = add(card.guid, "Card", card.name, card.description)
                taken.setPositionSmooth = function() played[card.guid] = true end
                return taken
            end
        end
        error("Unknown card " .. params.guid)
    end
    function obj.putObject(source)
        if obj.type == "Deck" then
            assert(not merging[guid], "Two pending merges into " .. guid)
            merging[guid] = source.guid
            -- Incoming cards first to expose ambiguous same-title replacements.
            for _, card in ipairs(source.type == "Deck" and source.contents or {source}) do
                table.insert(obj.contents, 1, card)
            end
        else
            objects[source.guid] = nil
        end
    end
    return obj
end

local function run(globalScript, panelScript, fate, lords, warriors, kings, botf, hunt)
    local env = setmetatable({
        Color = {}, addHotkey = noop,
        log = function(event)
            if type(event) == "table" and (event[1] == "botf.remove" or event[1] == "botf.play") then
                error(table.concat(event, " "))
            end
        end,
        printToAll = noop,
        getObjectFromGUID = function(id) return objects[id] end,
        getAllObjects = function()
            local all = {}
            for _, obj in pairs(objects) do table.insert(all, obj) end
            return all
        end,
    }, {__index = _G})
    env._G = env
    local setupCards = assert(load(globalScript .. "\nIDs = IDsBase; return SetupBotFEventCards", "Global", "t", env))()
    env.UpdateIDs = noop
    for _, action in ipairs({env.FetchObject, env.RemoveObjectFromGame}) do
        local deck = add("test", "Deck", "", "")
        local other = add("other", "Deck", "", "")
        local loose = add("loose", "Card", "same", "")
        deck.contents = {{guid = "first", name = "same"}, {guid = "last", name = "same"}}
        assert(not action({BagID = deck.guid, ID = loose.guid}))
        assert(not action({BagID = other.guid, ID = "first"}))
        assert(not action({BagID = "missing", ID = loose.guid}))
        assert(objects.loose == loose and #deck.contents == 2)
        assert(action({BagID = deck.guid, ID = "last"}))
        assert(#deck.contents == 1 and deck.contents[1].guid == "first")
        assert(action({BagID = deck.guid, ID = "first"}))
        assert(not action({BagID = deck.guid, ID = "first"}))
        for _, id in ipairs({"test", "other", "loose", "first", "last"}) do objects[id] = nil end
    end
    local panel = setmetatable({self = {clearButtons = noop, createButton = noop}}, {__index = env})
    panel.Global = {call = function(name, args)
        if name == "SetupTheFateOfErebor" or name == "SetupTheFateOfErebor_NewCities" then return end
        return env[name](args)
    end}
    local configure = assert(load(panelScript .. [[
        return function(fate, lords, warriors, kings, botf, hunt)
            TheFateOfErebor, LordsOfMiddleEarth, WarriorsOfMiddleEarth = fate, lords, warriors
            KingsOfMiddleEarth, TheBreakingOfTheFellowship, HuntForTheRing = kings, botf, hunt
        end
    ]], "Game Panel", "t", panel))()
    configure(fate, lords, warriors, kings, botf, hunt)
    panel.ShowInformationText, panel.SpawnCharactersLords, panel.SpawnFactions = noop, noop, noop
    panel.SpawnTreebeard = noop
    local spawned = {}
    panel.GetSettingType = function() return "3D" end
    panel.SpawnCharacterInternal = function(_, config) spawned[config.Name] = true end
    -- Use each original card's GUID as a stand-in for its distinct table position.
    local gimli = {["78f279"] = "f86853", af7f13 = "de958e"}
    local moved = {}
    for original, replacement in pairs(gimli) do
        objects[original].getPosition = function() return original end
        objects[replacement].setPositionSmooth = function(position) moved[replacement] = position end
    end
    local thread = coroutine.create(function()
        panel.CreateHuntForTheRingMenu()
        for _, id in pairs(env.IDs.HftR) do
            assert((objects[id] ~= nil) == hunt, "Unexpected HftR token state: " .. id)
        end
        panel.SetupExpansionsStep()
        for _, name in ipairs({"Brand: King of Dale", "Dain: King Under the Mountain"}) do
            assert((spawned[name] == true) == (kings and not fate), "Unexpected ruler: " .. name)
        end
        assert((spawned["Theoden: King of the Riddermark"] == true) == kings)
        if fate and kings then
            for _, id in ipairs({"43a6a7", "754777", "a90518", "d1aa1a", "55b8d8", "9bdfb0"}) do
                assert(not objects[id], "Unexpected ruler card or token: " .. id)
            end
        end
        for original, replacement in pairs(gimli) do
            assert(moved[replacement] == (fate and original or nil), "Unexpected Gimli position: " .. replacement)
            if fate then assert(not objects[original], "Original Gimli still present: " .. original) end
        end
        if botf then setupCards({LoME = lords, WoME = warriors, KoME = kings}) end
        for _, id in ipairs({"792f54", "e7073a", "b9f8d6"}) do
            assert((objects[id] ~= nil) == (lords and not botf), "Unexpected Balrog component: " .. id)
        end
    end)
    local batches = {}
    for _, expansion in ipairs({ {fate, 3}, {lords, 4}, {warriors, 3}, {kings, 4} }) do
        if expansion[1] then table.insert(batches, expansion[2]) end
    end
    for frame = 1, 300 do
        assert(coroutine.resume(thread))
        if coroutine.status(thread) == "dead" then
            assert(#batches == 0 and not next(merging))
            return
        end
        if next(merging) then
            local count = 0
            for _ in pairs(merging) do count = count + 1 end
            assert(count == table.remove(batches, 1), "Expected one batch per expansion")
            -- Let the last source disappear several frames after the others.
            for _, source in pairs(merging) do
                objects[source] = nil
                assert(coroutine.resume(thread))
            end
            merging = {}
        end
    end
    error("Setup timed out")
end

return {
    add = add, run = run, played = played,
    insert = function(deck, id, name, description)
        table.insert(objects[deck].contents, {guid = id, name = name, description = description})
    end,
    deck = function(id) return objects[id].contents end,
}
