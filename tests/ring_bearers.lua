return function(scenario, t)
    scenario("Ring-bearers: replace one clone, change state and reload", function(game, save)
        local models = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
        local source = t.find(models, "912c22")
        local function spawn(tableState, guid, description, notes)
            local figure = tableState.spawn(setmetatable({GUID = guid, Description = description,
                GMNotes = notes, Nickname = ""}, {__index = source}))
            figure.type = "Figurine"
            figure.getLuaScript = function() return "" end
            figure.setLuaScript = function() end
            figure.setLock = function() end
            figure.destruct = function() tableState.objects[guid] = nil end
            return figure
        end
        local desc = source.Description .. "Role:RingBearers;Keep;"
        local notes = "Region:Rivendell;Other:42;"
        local first = spawn(game, "copy01", desc, notes)
        local second = spawn(game, "copy02", desc, notes)
        local function verify(state, id)
            state.global.call("UpdateIDs")
            local ids = state.global.call("GetIDs")
            local count = 0
            for _ in pairs(ids.RingInstances) do count = count + 1 end
            assert(count == 2 and ids.RingInstances.copy02 and ids.RingInstances[id])
            assert(ids.Companions.TheRingBearers == nil)
        end
        verify(game, "copy01")
        local prefs = game.load("c35be9")
        local target = t.find(models, "d67c12")
        local bag = game.load("0e5fd1")
        function bag.getObjects() return {{guid = target.GUID, name = "renamed", description = target.Description}} end
        function bag.takeObject()
            local model = spawn(game, target.GUID, target.Description, "")
            model.clone = function() return spawn(game, "copy03", target.Description, "") end
            return model
        end
        function bag.putObject(model) model.destruct() end
        local thread = coroutine.create(prefs.getVar("ReplaceObjects"))
        assert(coroutine.resume(thread, bag, {first}, {Patterns = {"Character;"}, PositionOffset = 0}, "2D"))
        while coroutine.status(thread) ~= "dead" do assert(coroutine.resume(thread)) end
        verify(game, "copy03")
        local replaced = game.objects.copy03
        assert(replaced.getDescription() == desc:gsub("3D", "2D") and replaced.getGMNotes() == notes)
        assert(second.getDescription() == desc and not game.objects.copy01)
        replaced.destruct()
        local changed = spawn(game, "copy04", target.Description .. "Keep;", notes)
        game.global.getVar("onObjectStateChange")(changed, "copy03")
        verify(game, "copy04")
        local restored = t.newTable(save)
        for _, obj in ipairs({second, changed}) do
            spawn(restored, obj.getGUID(), obj.getDescription(), obj.getGMNotes())
        end
        verify(restored, "copy04")
        restored.objects.copy02.destruct()
        restored.global.call("UpdateIDs")
        assert(restored.global.call("GetIDs").Companions.TheRingBearers == "copy04")
    end)
    local function check(game, save, label)
        local card = game.load(t.ringBearers)
        local companion = game.load(t.gandalf)
        local zone = game.load("128335")
        local figure = game.spawn(t.find(t.find(save.ObjectStates, "0e5fd1").ContainedObjects, "912c22"))
        figure.type = "Figurine"
        if label ~= nil then
            card.setName(label)
            figure.setName(label)
        end
        local ally = {type = "Figurine", getDescription = function() return "Character;3D;" end}
        local figures = {{hit_object = ally}}
        game.physics.cast = function(params)
            if params.origin[1] == 27.6 then return figures end
            return {{hit_object = companion}}
        end
        local global = game.global
        global.call("UpdateIDs")
        local ids = global.call("GetIDs")
        assert(ids.Cards.RingBearers == card.getGUID())
        assert(ids.Companions.TheRingBearers == figure.getGUID(), "figure lost after rename")
        local function event(name, object)
            global.getVar(name)(zone, object)
        end
        local original = card.getDescription()
        event("onObjectEnterZone", card)
        event("onObjectLeaveZone", card)
        assert(card.getDescription() == original and #card.buttons == 0)
        companion.setDescription(companion.getDescription():gsub("Fellowship;", ""))
        figures[2] = {hit_object = ally}
        event("onObjectEnterZone", companion)
        t.button(card, "2")
        assert(companion.getDescription():find("Fellowship;", 1, true))
        global.call("UpdateIDs")
        global.call("FellowshipMenu")
        t.button(card, "2")
        figures[2] = nil
        event("onObjectLeaveZone", companion)
        t.button(card, "1")
        assert(not companion.getDescription():find("Fellowship;", 1, true))
        game.objects[card.getGUID()] = nil
        global.call("FellowshipMenu")
        assert(game.messages[#game.messages] == (t.ru and "Карта Хранителей Кольца не найдена. Верните её на стол." or "Missing Cards.RingBearers"))
        game.objects[figure.getGUID()] = nil
        global.call("UpdateIDs")
        assert(not global.call("GetIDs").Companions.TheRingBearers)
    end
    scenario("Ring-bearers: zone and recount", check)
    scenario("Ring-bearers: shared caption", function(game, save) check(game, save, "Общее имя") end)
    scenario("Ring-bearers: blank caption", function(game, save) check(game, save, "") end)
end
