return function(scenario, t)
    scenario("Empty Fellowship, Gollum and Smeagol", function(game, save)
        local global = game.global
        local cards = global.call("GetIDs").Cards
        local ring = game.load(cards.RingBearers)
        local gollum, smeagol = game.load(cards.Gollum), game.load(cards.Smeagol)
        local models = global.call("GetIDs").CharacterModels
        local units = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
        local figure = game.spawn(t.find(units, models.Gollum["3D"]))
        local incoming = game.spawn(t.find(units, models.Smeagol["3D"]))
        figure.setName("same")
        incoming.setName("same")
        game.load("416864").getObjects = function() return {} end
        global.call("UpdateIDs")
        game.physics.cast = function(params)
            if params.origin[1] == 32.9 then return {{hit_object = gollum}} end
            return {}
        end
        global.call("FellowshipMenu")
        assert(global.getVar("Guide") == cards.Gollum and figure.position)
        assert(ring.buttons[#ring.buttons - 1].label == "1")
        global.setVar("SearchingFellowship", true)
        function smeagol.setHiddenFrom() end
        function smeagol.setLock() end
        global.call("ReturnCompanionToFellowship", incoming)
        assert(global.getVar("Guide") == cards.Smeagol and smeagol.getDescription():find("Fellowship;"))
        assert(gollum.getPosition().x == 39.5 and figure.getPosition().x == 39.5)
    end)

    scenario("Separate and return a companion with blank names", function(game, save)
        local global = game.global
        local ids = global.call("GetIDs")
        local units = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
        local gimli = game.spawn(t.find(units, ids.CharacterModels.Gimli["3D"]))
        local card = game.load(ids.Cards.Gimli)
        local other = game.load(ids.Cards.Legolas)
        local bag, grave = game.load("043c9c"), game.load("416864")
        local token = {guid = ids.CompanionTokens.Gimli, description = "Counter;Companion;", name = ""}
        local holder = bag
        for _, container in ipairs({bag, grave}) do
            function container.getObjects() return holder == container and {token} or {} end
            function container.takeObject(params)
                assert(params.guid == token.guid and holder == container)
                holder = nil
                return token
            end
            function container.putObject(obj)
                assert(not holder and obj == token)
                holder = container
            end
        end
        for _, obj in ipairs({card, other, gimli}) do obj.setName("") end
        for _, obj in ipairs({card, other}) do
            obj.setDescription(obj.getDescription() .. "Fellowship;")
            function obj.setHiddenFrom() end
            function obj.setLock() end
        end
        game.physics.cast = function() return {} end
        global.setVar("SearchingFellowship", true)
        global.setVar("Guide", card.getGUID())
        assert(global.call("SeparateCompanionFromFellowship", "Gimli") == card)
        assert(global.getVar("Guide") == "" and holder == grave)
        assert(card.getDescription():find("Separated;") and other.getDescription():find("Fellowship;"))
        global.call("ReturnCompanionToFellowship", gimli)
        assert(holder == bag and card.getDescription():find("Fellowship;") and not other.position)
    end)

    scenario("Character templates and role variants ignore captions", function(game, save)
        local panel = game.load(t.panelId)
        local units = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
        local ids = game.global.call("GetIDs")
        local bag, contents = {}, {}
        for _, unit in ipairs(units) do
            table.insert(contents, {guid = unit.GUID, name = "same", description = unit.Description})
        end
        function bag.getObjects() return contents end
        function bag.takeObject(params)
            local obj = game.spawn(t.find(units, params.guid))
            obj.setName("")
            function obj.setLock() end
            return obj
        end
        local count = 0
        for role, models in pairs(ids.CharacterModels) do
            for setting, guid in pairs(models) do
                local model = panel.getVar("GetCharacterFromComponentBag")(bag, {Role = role}, setting)
                assert(model.getGUID() == guid and model.getDescription():find(";" .. setting .. ";"))
                if setting ~= "3D" then game.objects[guid] = nil end
                count = count + 1
            end
        end
        assert(count == 90)
        game.global.call("UpdateIDs")
        ids = game.global.call("GetIDs")
        for role, models in pairs(ids.CharacterModels) do
            local key = role == "RingBearers" and "TheRingBearers" or role
            assert((ids.Companions[key] or ids.Minions[key]) == models["3D"], role)
        end
        local clone = game.spawn({GUID = "newid1", Name = "Figurine", Nickname = "same",
            Description = "Character;3D;Ruler;Role:Thranduil;"})
        game.global.call("UpdateIDs")
        assert(not ids.Companions.Thranduil)
        game.objects[ids.CharacterModels.Thranduil["3D"]] = nil
        game.global.call("UpdateIDs")
        assert(ids.Companions.Thranduil == clone.getGUID())
    end)
end
