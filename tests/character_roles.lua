return function(scenario, t)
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
