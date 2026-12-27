return function(scenario, t)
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
        assert(game.messages[#game.messages] == "Missing Cards.RingBearers")
        game.objects[figure.getGUID()] = nil
        global.call("UpdateIDs")
        assert(not global.call("GetIDs").Companions.TheRingBearers)
    end
    scenario("Ring-bearers: zone and recount", check)
    scenario("Ring-bearers: shared caption", function(game, save) check(game, save, "Общее имя") end)
    scenario("Ring-bearers: blank caption", function(game, save) check(game, save, "") end)
end
