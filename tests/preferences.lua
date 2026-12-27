return function(scenario, t)
    local function setup(game)
        local cube = game.load("74cc15")
        local effects = {}
        cube.AssetBundle = {playTriggerEffect = function(id) table.insert(effects, id) end}
        cube.call("onLoad")
        local prefs = game.load("c35be9")
        prefs.call("onLoad")
        return prefs, cube, effects
    end

    local function apply(game, prefs)
        t.click(prefs, "Apply", "ApplyButton")
        game.wait(0.3)
        assert(not prefs.getVar("ApplySettingsFlag"))
    end

    scenario("Sound: menu, cube, preferences, cancel and reload", function(game)
        local prefs, cube = setup(game)
        local panel = game.load(t.panelId)
        panel.setVar("Phase", 0)
        panel.setVar("Turn", 0)
        panel.setVar("NextStep", "BeginMenu")
        panel.getVar("startLuaCoroutine")(panel, "MainCoroutine")
        local function check(muted)
            game.wait(0.2)
            local sound = muted and "Off" or "On"
            assert(game.global.getVar("Mute") == muted)
            assert(cube.getDescription() == (muted and "SoundCube;Muted;" or "SoundCube;"))
            assert(prefs.getVar("Sound") == sound)
            assert(prefs.getGMNotes():find("Sound:" .. sound .. ";", 1, true))
            t.button(cube, "Sound\nEffects\n(" .. (muted and "Muted" or "Active") .. ")")
            t.button(panel, "Sound Effects: " .. sound:upper())
        end
        check(false)
        t.click(panel, "Sound Effects: ON", "ToggleMute")
        check(true)
        t.click(cube, "Sound\nEffects\n(Muted)", "ToggleMute")
        check(false)
        prefs.call("SoundEffectsOff")
        t.click(prefs, "Cancel", "CancelButton")
        check(false)
        prefs.call("SoundEffectsOff")
        apply(game, prefs)
        check(true)
        game.global.setVar("Mute", false)
        prefs.call("onLoad")
        cube.call("onLoad")
        check(true)
        prefs.call("SoundEffectsOn")
        apply(game, prefs)
        check(false)
    end)

    for mode, counts in pairs({Always = {1, 2, 3}, Once = {1, 1, 1}, Never = {0, 0, 0}}) do
        scenario("Nazgul: reserve, second move and Hunt Pool " .. mode, function(game, save)
            local prefs, _, effects = setup(game)
            game.global.call("InitRegions")
            game.global.call("InitGrid")
            t.click(prefs, mode, "Scream" .. mode)
            assert(prefs.getVar("Scream") == "Once")
            t.click(prefs, "Cancel", "CancelButton")
            assert(prefs.getVar("ScreamSettingType") == "Once")
            t.click(prefs, mode, "Scream" .. mode)
            apply(game, prefs)
            assert(prefs.getVar("Scream") == mode)
            prefs.call("onLoad")
            assert(prefs.getVar("Scream") == mode)
            local units = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
            local data = t.find(units, "1b28a5")
            local unit = game.spawn(setmetatable({LuaScript = t.find(save.ObjectStates, "52d72d").LuaScript},
                {__index = data}))
            unit.setPosition({37.79, 1, -12.31})
            unit.call("onLoad")
            assert(unit.getGMNotes() == "Region:Nazgul Reinforcements;", unit.getGMNotes())
            for i, z in ipairs({-5.7, -7.2}) do
                unit.call("onPickUp", "Red")
                unit.setPosition({12.3, 1, z})
                unit.call("onDrop", "Red")
                assert(#effects == counts[i], unit.getGMNotes())
            end
            local bag = game.load("002387")
            function bag.getQuantity() return 1 end
            function bag.shuffle() end
            function bag.takeObject() end
            bag.getVar("Player").Blue.pingTable = function() end
            bag.call("onLoad")
            t.click(bag, "Draw Tile", "DrawHuntTile")
            game.wait(0.3)
            assert(#effects == counts[3])
            for _, effect in ipairs(effects) do assert(effect == 8) end
        end)
    end

    scenario("Sound: missing cube stays muted", function(game)
        local prefs = game.load("c35be9")
        prefs.call("onLoad")
        assert(prefs.getVar("Sound") == "Off")
        prefs.call("SoundEffectsOn")
        apply(game, prefs)
        assert(game.global.getVar("Mute") and prefs.getGMNotes():find("Sound:Off;", 1, true))
        game.global.call("PlaySound", {ID = 8})
    end)

    scenario("Sound: ruler changes still apply while muted", function(game, save)
        local _, cube, effects = setup(game)
        local board = game.load("3caf09")
        board.setVar("RefreshPanel", function() end)
        local units = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
        local brand = game.spawn(t.find(units, "3d983d"))
        function brand.setColorTint() end
        game.global.call("UpdateIDs")
        cube.call("ToggleMute")
        board.call("BlackBrand")
        assert(brand.getName() == "Brand: Corrupted Ruler" and #effects == 0)
        cube.call("ToggleMute")
        board.call("WhiteBrand")
        assert(#effects == 1 and effects[1] == 42)
    end)

    scenario("Sound: mute combat hits and ordinary effects without losing hits", function(game)
        local _, cube, effects = setup(game)
        for _, id in ipairs({"4b6f4c", "92a611"}) do
            local panel = game.load(id)
            panel.UI = {setAttribute = function() end}
            panel.setVar("SIDE_SA", id == "92a611")
            local cubes = panel.getTable("BATTLE_HITS_CUBES")
            for i = 1, 10 do cubes[i] = cube end
            local info = {type = "Combat", total_hits = 0, roll_die_hits = 0}
            for i = 1, 2 do
                local before = #effects
                cube.call("ToggleMute")
                panel.getVar("addHit")(1, {setColorTint = function() end}, {hits = 1, target = "enemy"}, info, true)
                game.global.call("PlaySound", {ID = 8})
                assert(info.total_hits == i and #effects == before + (i == 1 and 0 or 2))
            end
        end
    end)

    scenario("Preferences: ignore legacy scale and preserve model settings", function(game)
        local panel = game.load("c35be9")
        local notes = panel.getGMNotes()
        assert(not notes:find("Scale:", 1, true))
        panel.setGMNotes("Scale:110;" .. notes)
        panel.call("onLoad")
        assert(panel.getTable("Settings").FigureScale == nil)
        for _, button in ipairs(panel.buttons) do
            assert(not button.click_function:find("Scale") and not button.label:find("%%"))
        end
        t.button(panel, "Figure Models")
        panel.call("Armies2D")
        panel.call("RecordPreferences")
        assert(not panel.getGMNotes():find("Scale:", 1, true))
        panel.call("onLoad")
        assert(panel.getTable("Settings").ArmiesType == "2D")
    end)
end
