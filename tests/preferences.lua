return function(scenario, t)
    local function setup(game)
        local cube = game.load("74cc15")
        local effects = {}
        cube.AssetBundle = {playTriggerEffect = function(id) table.insert(effects, id) end}
        assert(cube.getPosition().y < 0 and not cube.getVar("ToggleMute"))
        local prefs = game.load("c35be9")
        prefs.call("onLoad")
        return prefs, cube, effects
    end

    local function apply(game, prefs)
        t.click(prefs, "Apply", "ApplyButton")
        -- A model change yields per template and the dice pass visits every object.
        for _ = 1, 60 do
            if not prefs.getVar("ApplySettingsFlag") then break end
            game.tick()
        end
        assert(not prefs.getVar("ApplySettingsFlag"))
    end

    scenario("Sound: menu, hidden source, preferences, cancel and reload", function(game)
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
            assert(#cube.buttons == 0)
            t.button(panel, t.labels[sound])
        end
        check(false)
        t.click(panel, t.labels.On, "ToggleMute")
        check(true)
        t.click(panel, t.labels.Off, "ToggleMute")
        check(false)
        prefs.call("SoundEffectsOff")
        t.click(prefs, "Cancel", "CancelButton")
        check(false)
        prefs.call("SoundEffectsOff")
        apply(game, prefs)
        check(true)
        game.global.setVar("Mute", false)
        prefs.call("onLoad")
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
            local movementTint
            game.global.setVar("printToAll", function(message, tint)
                if message:find(t.ru and "перемещает фигуру «" .. unit.getName() or "Player moved Nazgul", 1, true) then movementTint = tint end
            end)
            for i, z in ipairs({-5.7, -7.2}) do
                local color = i == 1 and "Black" or "Red"
                unit.call("onPickUp", color)
                unit.setPosition({12.3, 1, z})
                unit.call("onDrop", color)
                if color == "Black" then
                    assert(movementTint[1] > 0.8 and movementTint[2] > 0.8 and movementTint[3] > 0.8)
                else
                    assert(movementTint == "Red")
                end
                assert(#effects == counts[i], unit.getGMNotes())
            end
            local bag = game.load("002387")
            function bag.getQuantity() return 1 end
            function bag.shuffle() end
            function bag.takeObject() end
            bag.getVar("Player").Blue.pingTable = function() end
            bag.call("onLoad")
            t.click(bag, t.ru and "Взять жетон" or "Draw Tile", "DrawHuntTile")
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
        local _, _, effects = setup(game)
        local board = game.load("3caf09")
        board.setVar("RefreshPanel", function() end)
        local units = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
        local brand = game.spawn(t.find(units, "3d983d"))
        function brand.setColorTint() end
        game.global.call("UpdateIDs")
        game.global.call("SetMute", {muted = true})
        board.call("BlackBrand")
        assert(brand.getName() == (t.ru and "Бранд — Правитель, порабощенный Тьмой" or "Brand: Corrupted Ruler") and #effects == 0)
        game.global.call("SetMute", {muted = false})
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
                game.global.call("SetMute", {muted = i == 1})
                panel.getVar("addHit")(1, {setColorTint = function() end}, {hits = 1, target = "enemy"}, info, true)
                game.global.call("PlaySound", {ID = 8})
                assert(info.total_hits == i and #effects == before + (i == 1 and 0 or 2))
            end
        end
    end)

    scenario("Preferences: localized captions, layout and button bindings", function(game)
        local panel = setup(game)
        local headings = t.ru and {"Настройки", "Войска", "Персонажи", "Фракции", "Назгулы",
            "Роковая гора", "Поселения", "Кубики", "Звук", "Крик назгула", "Предупреждения"}
            or {"Preferences", "Armies", "Characters", "Factions", "Nazgûl",
            "Mount Doom", "Settlements", "Dice", "Sound effects", "Nazgûl scream", "Rule warnings"}
        local labels = t.ru and {"3D", "2D", "Круг", "3D", "2D", "Квадрат", "3D", "2D", "Круг",
            "3D", "2D", "Круг", "Квадрат", "3D", "На карте", "3D", "На карте", "Обычные", "Юбилейные",
            "Вкл.", "Выкл.", "Всегда", "Один раз", "Никогда", "Вкл.", "Выкл.", "Отмена", "Применить"}
            or {"3D", "2D", "Round", "3D", "2D", "Square", "3D", "2D", "Round",
            "3D", "2D", "Round", "Square", "3D", "Flat", "3D", "Flat", "Original", "Anniversary",
            "On", "Off", "Always", "Once", "Never", "On", "Off", "Cancel", "Apply"}
        local function checkLayout(pending)
            local controls, captions = {}, 0
            for _, button in ipairs(panel.buttons) do
                assert(button.function_owner == panel and type(panel.getVar(button.click_function)) == "function")
                local x, z = button.position[1], button.position[3]
                local w, h = button.width / 1920, button.height / 1920
                -- Frame and dividers measured on the square texture. Allow for TTS button padding.
                local center = z / 3.74 + 0.5
                for _, divider in ipairs({0.024, 0.131, 0.413, 0.630, 0.847, 0.976}) do
                    assert(math.abs(center - divider) > math.max(h, button.font_size / 2000) / 3.74 + 0.006,
                        button.label .. " overlaps a divider")
                end
                if button.width == 0 then
                    captions = captions + 1
                    assert(button.height == 0 and button.label == headings[captions], button.label)
                else
                    assert(button.label == labels[#controls + 1] and #button.tooltip > 0, button.label)
                    assert(x - w > -0.55 and x + w < 1.70)
                    for _, other in ipairs(controls) do
                        assert(math.abs(x - other.position[1]) >= w + other.width / 1920 + 0.03 or
                            math.abs(z - other.position[3]) >= h + other.height / 1920 + 0.03, button.click_function)
                    end
                    table.insert(controls, button)
                end
            end
            assert(captions == #headings and #controls == (pending and 28 or 26))
            return controls
        end
        for _, control in ipairs(checkLayout(false)) do
            panel.call(control.click_function)
            local selected = false
            for _, updated in ipairs(checkLayout(true)) do
                if updated.click_function == control.click_function then
                    selected = updated.color[1] > updated.color[2]
                end
            end
            assert(selected, control.click_function)
            t.click(panel, "Cancel", "CancelButton")
        end
        checkLayout(false)
    end)

    scenario("Preferences: cancel, apply twice and reload all rows", function(game)
        local panel = setup(game)
        -- Check persistence independently of the models and physics on the live table.
        game.load("0e5fd1").getObjects = function() return {} end
        local doom = game.load("03e684")
        local removed = 0
        game.load("416864").putObject = function(obj)
            assert(obj == doom)
            removed = removed + 1
        end
        local function change()
            for _, handler in ipairs({"ArmiesRound", "CharactersSquare", "FactionsRound", "NazgulSquare",
                "MtDoomFlat", "Settlements3D", "DiceAnniversary", "SoundEffectsOff", "ScreamNever", "WarningsOff"}) do
                panel.call(handler)
            end
        end
        local initial = panel.getGMNotes()
        change()
        t.click(panel, "Cancel", "CancelButton")
        assert(panel.getGMNotes() == initial and game.global.getVar("RulesWarnings") and removed == 0)
        local expected = "Characters:Square;Nazgul:Square;Armies:Marble;Factions:Marble;MtDoom:Flat;"
            .. "Settlements:3D;Sound:Off;Scream:Never;Warnings:Off;Dice:Anniversary;"
        for i = 1, 2 do
            change()
            apply(game, panel)
            assert(panel.getGMNotes() == expected and removed == 1, panel.getGMNotes())
            assert(game.messages[#game.messages] == (t.ru and "Настройки применены." or "Changes to Preferences Completed."))
        end
        panel.call("onLoad")
        assert(panel.getGMNotes() == expected and not game.global.getVar("RulesWarnings"))
        assert(panel.getVar("Scream") == "Never" and game.global.getVar("Mute"))
        local settings = panel.getTable("Settings")
        assert(settings.DiceType == "Anniversary" and settings.MountDoomType == "Flat" and settings.SettlementsType == "3D")
        assert(settings.CharactersType == "Square" and settings.NazgulType == "Square")
        assert(settings.ArmiesType == "Marble" and settings.FactionsType == "Marble")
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
        panel.call("Armies2D")
        panel.call("RecordPreferences")
        assert(not panel.getGMNotes():find("Scale:", 1, true))
        panel.call("onLoad")
        assert(panel.getTable("Settings").ArmiesType == "2D")
    end)
end
