-- TFoE pp. 44–45, LoME pp. 30–31, KoME p. 18.
return function(scenario, t)
    for _, case in ipairs({
        {name = "original", flags = "LoME;", location = "Erebor"},
        {name = "alternative", flags = "LoME;", alternate = true, location = "Erebor"},
        {name = "TFoE original", flags = "LoME;TFoE;", location = "Iron Hills or Ered Luin"},
        {name = "TFoE alternative", flags = "LoME;TFoE;", alternate = true, location = "Iron Hills or Ered Luin"},
        {name = "BotF", flags = "LoME;TFoE;BotF;"},
        {name = "without LoME", flags = "TFoE;"},
        {name = "second turn", flags = "LoME;TFoE;", turn = 2},
    }) do
        scenario("Gimli: " .. case.name, function(game, save)
            game.load(t.ringBearers)
            game.physics.cast = function() return {} end
            local panel = t.restore(game, "Panel;Round:1;Turn:" .. (case.turn or 1)
                .. ";Phase:2;Step:Phase2;Versus:1v1;" .. case.flags)
            if case.location then
                panel.call("CreateAlternateCompanionMenu")
                if case.alternate then
                    t.click(panel, "Gimli: Son of Gloin", "ToggleGimli")
                    panel.call("CreateAlternateCompanionMenu")
                    t.button(panel, "Gimli: Dwarven Lord*")
                end
                t.click(panel, "Continue", "Continue")
                local fate = case.flags:find("TFoE;", 1, true)
                local original, alternate = fate and "f86853" or "78f279", fate and "de958e" or "af7f13"
                game.load(original).setName("same")
                game.load(alternate).setName("same")
                -- Stop after the real selection, before moving cards into the bag.
                local setup = coroutine.create(panel.getVar("SetupCompanionsStep"))
                assert(coroutine.resume(setup))
                assert(game.global.call("GetIDs").CompanionCards[4] == (case.alternate and alternate or original))
            end
            panel.call("Phase2_FellowshipStep")
            local text = panel.buttons[2].label
            if case.location then
                -- The public reminder must not reveal the secret companion choice.
                local place = t.ru and (case.location == "Erebor" and "Эребор" or "Железные холмы или Эред Луин") or case.location
                assert(text:find(t.ru and "Гимли — владыка гномов" or "Gimli: Dwarven Lord", 1, true) and text:find(place, 1, true), text)
                assert(not text:find(t.ru and "сын Глоина" or "Son of Gloin", 1, true))
            else
                assert(not text:find(t.ru and "Гимли" or "Gimli", 1, true))
            end
        end)
    end

    local function board(game, ids)
        game.global.call("InitRegions")
        game.global.call("InitGrid")
        game.global.setVar("Scripting", true)
        game.load("c35be9").setTable("Settings", {SettlementsType = "3D"})
        for _, id in ipairs(ids) do
            local obj = game.load(id)
            function obj.setLock(value) obj.locked = value end
            function obj.destruct() game.objects[id] = nil end
        end
        return game.global.getTable("Regions")
    end

    for _, cities in ipairs({true, false}) do
        scenario("TFoE New Cities " .. tostring(cities), function(game)
            local regions = board(game, {"d5aeaa","7d50c0","db77a1","fb9626","8f175c","55e47b","7318b5",
                "a55f2c","d39196","492ce6","189a1d","42366d","c537fa","2df5ce","29981e","1d784f"})
            local objects = game.objects
            local fort
            objects["42366d"].clone = function()
                fort = {setPosition = function() end, setRotation = function() end, setLock = function() end}
                return fort
            end
            game.load("416864").putObject = function(obj) objects[obj.getGUID()] = nil end
            local panel = t.restore(game, "Panel;Round:0;Turn:0;Phase:0;Step:TheFateOfEreborMenu;Versus:1v1;TFoE;")
            game.wait(0.1)
            if not cities then t.click(panel, "Included: New Cities", "ToggleNewCities") end
            -- Dispatch the board setup, leaving deck merges to event_decks.lua.
            local setup = coroutine.create(panel.getVar("SetupFateOfEreborExpansion"))
            assert(coroutine.resume(setup))
            game.wait(1)
            local erebor, dale, hills = regions.Erebor, regions.Dale, regions["Iron Hills"]
            assert(erebor.Side == "Shadow" and erebor.Control == "Shadow" and erebor.Nation == "Sauron")
            assert(erebor.Settlement == "Stronghold" and erebor.Starting.R == 2 and objects.d39196.getRotation().z == 180)
            objects.d39196.call("onCollisionEnter", {})
            game.global.call("CalculateVictoryPoints")
            assert(game.global.getTable("VictoryPoints").Shadow == 0, "TFoE Erebor scored for Shadow")
            assert(fort and dale.Settlement == "Fortification" and dale.Nation == "" and dale.Points == 0)
            assert(hills.Nation == "Dwarves" and hills.Settlement == "City" and hills.Starting.L == 1 and hills.Starting.R == 2)
            assert(not objects.db77a1 and not objects.fb9626 and not objects["8f175c"])
            assert(objects.a55f2c.getRotation().z == 0)
            for _, name in ipairs({"Ered Luin", "South Rhun"}) do
                local region = regions[name]
                assert(region.Settlement == (cities and "City" or "Town"), name .. ": " .. region.Settlement)
                assert(region.Points == (cities and 1 or 0))
            end
            assert(regions["Ered Luin"].Starting.R == 2)
            local dwarves = game.global.getTable("PoliticalTrack").Dwarves
            assert(dwarves.Active, "Dwarves inactive before collision")
            objects.a55f2c.call("onCollisionEnter", {})
            assert(dwarves.Active and dwarves.Level == 3 and not dwarves.AtWar)
            assert((objects.c537fa ~= nil) == cities and (objects["2df5ce"] ~= nil) == cities)
        end)
    end

    scenario("KoME: Theoden and control of Helm's Deep", function(game, save)
        local regions = board(game, {"534719","c9bcd7","011a2a","ef398b","231cc7","04cc5c","d0b340","976dbc"})
        local units = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
        local king = game.spawn(t.find(units, "51d8e0"))
        function king.setColorTint() end
        game.load("74cc15").AssetBundle = {playTriggerEffect = function() end}
        local corruption = game.load("3caf09")
        game.global.call("UpdateIDs")
        local marker = game.objects["04cc5c"]
        local function change(shadow, corrupt)
            marker.setRotation({0, 135, shadow and 180 or 0})
            marker.call("onCollisionEnter", {})
            game.wait(0.3)
            assert(regions["Helm's Deep"].Control == (shadow and "Shadow" or "FreePeoples"))
            assert(game.global.call("HelmsDeepInCorruptPosition") == corrupt)
            assert(marker.getRotation().z == (shadow and 180 or 0))
        end
        king.setName("Theoden: Corrupted Ruler")
        change(true, false)
        change(false, false)
        corruption.call("BlackTheoden")
        assert(king.getName() == (t.ru and "Теоден — Правитель, порабощенный Тьмой" or "Theoden: Corrupted Ruler"))
        king.setName("custom")
        change(false, false)
        change(true, true)
        local before = #game.messages
        change(true, true)
        assert(#game.messages == before)
        assert(game.objects.c9bcd7.locked and game.objects["011a2a"].locked)
        change(false, false)
        before = #game.messages
        change(false, false)
        assert(#game.messages == before)
        corruption.call("GrayTheoden")
        change(true, false)
        change(false, false)
        assert(game.objects.ef398b.locked and game.objects["231cc7"].locked)
    end)
end
