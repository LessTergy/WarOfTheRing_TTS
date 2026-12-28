-- Base rules pp. 26, 30–32, 46. Use the actual unit templates from the components bag.
local isengard, southron, saruman = "3a354c", "1a4eba", "d2697c"
local gondor, leader = "1bd323", "4c9061"

return function(scenario, t)
    scenario("Models: equal captions, distinct nations and Nazgul bases", function(game, save)
        local panel = game.load(t.panelId)
        local bag = game.load("0e5fd1")
        local templates = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
        local items = {}
        for _, obj in ipairs(templates) do
            table.insert(items, 1, {guid = obj.GUID, description = obj.Description, name = "same"})
        end
        function bag.getObjects() return items end
        function bag.takeObject(params)
            local obj = game.spawn(t.find(templates, params.guid))
            obj.setName("same")
            function obj.setLock() end
            return obj
        end
        local get = panel.getVar("GetUnitFromComponentBag")
        local elf = get(bag, {Unit = "ElvesRegular", Name = "same"}, "3D")
        local dwarf = get(bag, {Unit = "DwarvesRegular", Name = "same"}, "3D")
        assert(elf.getGUID() == "2d13d4" and dwarf.getGUID() == "1ea068")
        assert(get(bag, {Unit = "Nazgul", Name = "same"}, "Marble").getGUID() == "891798")
        assert(get(bag, {Unit = "Nazgul", Name = "same"}, "Square").getGUID() == "8ffd8c")
        for _, obj in ipairs({elf, dwarf}) do obj.setGMNotes("Region:Rivendell;") end
        assert(game.global.call("PositionUnit", {Unit = "ElvesRegular", Name = "same",
            FromLocation = "Rivendell", ToLocation = "Elven Reinforcements", Position = {1, 2, 3}}))
        assert(elf.getGMNotes() == "Region:Elven Reinforcements;" and not dwarf.position)
        local prefs = game.load("c35be9")
        local target = t.find(templates, "e4a44f")
        items = {{guid = target.GUID, name = "same", description = target.Description}}
        local function model(id, data)
            local obj = game.spawn(setmetatable({GUID = id}, {__index = data}))
            obj.type = "Figurine"
            obj.setLock, obj.setLuaScript = function() end, function() end
            return obj
        end
        function bag.takeObject()
            local template = model(target.GUID, target)
            function template.clone() return model("newElf", target) end
            return template
        end
        function bag.putObject() end
        for _, obj in ipairs({elf, dwarf}) do
            obj.type = "Figurine"
            function obj.getLuaScript() return "" end
            function obj.destruct() game.objects[obj.getGUID()] = nil end
        end
        local thread = coroutine.create(prefs.getVar("ReplaceObjects"))
        assert(coroutine.resume(thread, bag, {elf, dwarf}, {Patterns = {"Regular;"}, PositionOffset = 0}, "2D"))
        while coroutine.status(thread) ~= "dead" do assert(coroutine.resume(thread)) end
        assert(game.objects.newElf.getGMNotes() == "Region:Elven Reinforcements;")
        assert(not game.objects[elf.getGUID()] and game.objects[dwarf.getGUID()])
    end)
    local function army(game, save)
        local units = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
        local selected = {}
        local function add(id, unselected)
            local template = t.find(units, id)
            local copy = setmetatable({GUID = id .. "-" .. (#selected + 1)}, {__index = template})
            local unit = game.spawn(copy)
            if id == saruman then
                unit.setDescription(template.Description .. "Role:Saruman;")
                unit.setName("")
            end
            unit.setPosition({10 + #selected / 10, 1, 8})
            unit.setGMNotes("Region:Minas Tirith;")
            if not unselected then table.insert(selected, unit) end
            return unit
        end
        return selected, add
    end

    local function roller(game, shadow)
        local panel = game.load(shadow and "92a611" or "4b6f4c")
        panel.UI = {setAttribute = function() end}
        panel.setVar("SIDE_SA", shadow)
        panel.setVar("COLOURS", panel.getVar(shadow and "COLOURS_SA" or "COLOURS_FP"))
        return panel
    end

    local function count(game, selected, color, panel, size, elites, leadership)
        local start = #game.messages + 1
        game.global.getVar("Player")[color].getSelectedObjects = function() return selected end
        game.global.call("countSelectedUnits", color)
        local report = table.concat(game.messages, "\n", start)
        assert(report:find((t.ru and "Обычные / элитные / предводители — %d/%d/%d " or "R/E/L: %d/%d/%d "):format(size - elites, elites, leadership), 1, true), report)
        assert(report:find((t.ru and "Сила — %d    Лидерство — %d" or "Strength: %d    Leadership: %d"):format(size, leadership), 1, true), report)
        assert(panel.getVar("CURRENT_PANEL") == "Combat")
        assert(panel.getVar("ROLL_COUNT") == math.min(size, 5))
        assert(panel.getVar("REROLL_COUNT") == math.min(leadership, 5))
        return report
    end

    scenario("Count Selected Units: spectator, GM and mixed armies", function(game, save)
        t.restore(game, "Panel;Round:2;Turn:2;Phase:5;Step:Phase5;Versus:1v1;")
        local sa, fp = roller(game, true), roller(game, false)
        local selected, add = army(game, save)
        local players = game.global.getVar("Player")
        players.Black = {seated = true}
        game.global.call("countSelectedUnits")
        game.global.call("countSelectedUnits", "")
        game.global.call("countSelectedUnits", "Grey")
        add(gondor)
        count(game, selected, "Black", fp, 1, 0, 0)
        assert(sa.getVar("CURRENT_PANEL") == "")
        add(isengard)
        local report = count(game, selected, "Black", sa, 1, 1, 0)
        assert(report:find(t.ru and "предводители — 1/0/0 " or "R/E/L: 1/0/0 ", 1, true))
        count(game, selected, "Blue", fp, 1, 0, 0)
    end)

    scenario("Both roll panels: private stats with empty seats", function(game)
        local players = game.global.getVar("Player")
        players.Blue.seated, players.Red.seated = false, false
        players.Black = {color = "Black", seated = true}
        local lines = {}
        game.global.setVar("printToColor", function(message, color)
            assert(color == "Black")
            table.insert(lines, message)
        end)
        local fp, sa = roller(game, false), roller(game, true)
        fp.call("uiShowStats", {color = "Grey"})
        sa.call("uiShowStats")
        assert(#lines == 0)
        fp.call("uiShowStats", players.Black)
        assert(table.concat(lines):find(t.ru and "Боевых бросков ещё нет" or "Zero Combat Rolls"))
        game.global.call("UpdateDiceStats", {Type = "Combat", Side = "FreePeoples", Result = 1})
        game.global.call("UpdateDiceStats", {Type = "Combat", Side = "Shadow", Result = 6})
        players.Blue.seated = true
        for _, panel in ipairs({sa, fp}) do
            lines = {}
            panel.call("uiShowStats", players.Black)
            local report = table.concat(lines)
            assert(report:find(" 1: 100.0% (1/1)", 1, true) and report:find(" 6: 100.0% (1/1)", 1, true))
        end
    end)

    for _, mode in ipairs({"1v1", "1v2", "2v2"}) do
        for _, wizard in ipairs({false, true}) do
            scenario("Leadership " .. mode .. " Saruman " .. tostring(wizard), function(game, save)
                t.restore(game, "Panel;Round:2;Turn:2;Phase:5;Step:Phase5;Versus:" .. mode .. ";")
                local sa, fp = roller(game, true), roller(game, false)
                local selected, add = army(game, save)
                if wizard then add(saruman, true) end
                add(isengard)
                add(gondor)
                add(leader)
                count(game, selected, "Red", sa, 1, 1, wizard and 1 or 0)
                assert(fp.getVar("CURRENT_PANEL") == "")
                add(southron)
                local bonus = wizard and mode ~= "1v1"
                local leadership = wizard and (bonus and 2 or 1) or 0
                local report = count(game, selected, "Red", sa, 2, 2, leadership)
                assert((report:find(t.ru and "южане и истерлинги" or "Southron/Easterling", 1, true) ~= nil) == bonus)
                count(game, selected, "Blue", fp, 1, 0, 1)
                game.global.getTable("PLAYER_SETTINGS").Blue.target_friendly_units = false
                count(game, selected, "Blue", sa, 2, 2, leadership)
                if mode ~= "1v1" then count(game, selected, "Yellow", sa, 2, 2, leadership) end
            end)
        end
    end

    -- Only physics, sound and the passage of time are simulated.
    local function fixedRoll(panel, rolls, rerolls, colours)
        panel.setVar("Wait", {
            time = function(callback) callback() end,
            condition = function(callback, ready) assert(ready()) callback() end,
        })
        local cubes = panel.getTable("BATTLE_HITS_CUBES")
        for i = 1, 10 do cubes[i] = {AssetBundle = {playTriggerEffect = function() end}} end
        local dice = {}
        panel.setVar("getObjectFromGUID", function(id) return dice[id] end)
        panel.setVar("createDice", function(first, ids, qty, start)
            for i = start, start + qty - 1 do
                local id = (first and "roll" or "reroll") .. i
                local value = assert((first and rolls or rerolls)[i], "Extra die " .. id)
                ids[i] = id
                dice[id] = {
                    resting = true, isDestroyed = function() return false end,
                    roll = function() end,
                    setColorTint = function(value) if colours then colours[id] = value end end,
                    getRotationValue = function() return value end,
                    destruct = function() dice[id] = nil end,
                }
            end
        end)
        panel.call("beginRoll")
        local info = panel.getTable("HISTORY")[1]
        assert(info.completed and not info.failed)
        return info
    end

    for _, shadow in ipairs({false, true}) do
        local side = shadow and "Shadow" or "Free Peoples"
        scenario("Roll tabs, hit colours and reload: " .. side, function(game)
            local panel = roller(game, shadow)
            roller(game, not shadow)
            local attrs, colours = {}, {}
            panel.UI.setAttribute = function(id, key, value) attrs[id .. "." .. key] = value end
            panel.getBoundsNormalized = function() return {size = {x = 1, y = 1, z = 1}} end
            panel.getScale = function() return {x = 1, z = 1} end
            panel.setVar("JSON", {encode = function(o) return o end, decode = function(o) return o end})
            panel.setVar("Wait", {
                time = function(callback) callback() end,
                condition = function(callback, ready) assert(ready()) callback() end,
            })
            panel.call("onLoad")
            local fp, sa = t.ru and "УД. СН" or "FP HITS", t.ru and "УД. ТЕНИ" or "SA HITS"
            local function labels()
                for _, tab in ipairs({"Combat", "General"}) do
                    assert(attrs["txt" .. tab .. "HitsFriendlyDesc.text"] == (shadow and sa or fp))
                    assert(attrs["txt" .. tab .. "HitsEnemyDesc.text"] == (shadow and fp or sa))
                end
            end
            labels()
            assert(panel.getVar("CURRENT_PANEL") == "Combat")
            if not shadow then assert(attrs["btnSelectHunt.active"] == false) end
            panel.call("uiSelectHunt")
            assert(panel.getVar("CURRENT_PANEL") == "Hunt")
            panel.call("uiSelectGeneral")
            panel.call("uiSetRollCount3")
            panel.call("uiSetRollToHit8")
            local info = fixedRoll(panel, {1, 2, 6}, {}, colours)
            assert(info.friendly_hits == 2 and info.total_hits == 1)
            assert(colours.roll1 == (shadow and "Blue" or "Red"))
            assert(colours.roll3 == (shadow and "Red" or "Blue"))
            panel.call("uiSetRollToHit9")
            panel.call("uiSetAdjustRoll")
            assert(info.friendly_hits == 1 and info.total_hits == 1)
            panel.call("uiSelectCombat")
            panel.call("uiSelectGeneral")
            assert(attrs["txtGeneralHitsFriendly.text"] == 1)
            local saved = panel.call("onSave")
            panel.setVar("HISTORY", {})
            panel.setVar("CURRENT_ROLL_ID", 0)
            attrs = {}
            panel.call("onLoad", saved)
            labels()
            assert(panel.getVar("CURRENT_PANEL") == "General" and attrs["txtGeneralHitsEnemy.text"] == 1)
            panel.call("uiClearRoll")
            assert(attrs["txtGeneralHitsFriendly.text"] == "-" and attrs["txtGeneralHitsEnemy.text"] == "-")
        end)

        scenario("Combat " .. side .. ": five dice and rerolls", function(game, save)
            t.restore(game, "Panel;Round:2;Turn:2;Phase:5;Step:Phase5;Versus:1v1;")
            local panel = roller(game, shadow)
            local selected, add = army(game, save)
            if shadow then add(saruman, true) end
            for i = 1, 6 do
                add(shadow and isengard or gondor)
                if not shadow then add(leader) end
            end
            count(game, selected, shadow and "Red" or "Blue", panel, 6, shadow and 6 or 0, 6)
            local info = fixedRoll(panel, {1,2,3,4,4}, {5,6,1,2,3})
            assert(info.reroll_qty == 5 and info.total_hits == 2)
        end)
        scenario("Combat " .. side .. ": misses limit rerolls", function(game)
            local panel = roller(game, shadow)
            panel.call("switchToCombat", {Strength = 5, Leadership = 4})
            local info = fixedRoll(panel, {5,6,5,4,1}, {5,4})
            assert(info.reroll_qty == 2 and info.total_hits == 4)
        end)
        scenario("Combat " .. side .. ": assault on sixes", function(game)
            local panel = roller(game, shadow)
            panel.call("switchToCombat", {Strength = 5, Leadership = 2})
            panel.call("uiSetRollToHit6")
            panel.call("uiSetRerollToHit6")
            local info = fixedRoll(panel, {5,6,1,2,3}, {5,6})
            assert(info.reroll_qty == 2 and info.total_hits == 2)
        end)
        scenario("Combat " .. side .. ": leadership and ADJUST", function(game)
            local panel = roller(game, shadow)
            panel.call("switchToCombat", {Strength = 5, Leadership = 2})
            local info = fixedRoll(panel, {5,6,1,2,3}, {5,6})
            assert(info.reroll_qty == 2 and info.total_hits == 4)
            for _, threshold in ipairs({6, 5}) do
                panel.call("uiSetRollToHit" .. threshold)
                panel.call("uiSetRerollToHit" .. threshold)
                panel.call("uiSetAdjustRoll")
                assert(info.completed and info.total_hits == (threshold == 6 and 2 or 4))
                assert(table.concat(info.roll_results) == "56123" and table.concat(info.reroll_results) == "56")
            end
        end)
    end

    for _, case in ipairs({
        {name = "five and return"},
        {name = "remove excess and block exit", six = true, enemy = isengard},
        {name = "Shadow controls Minas Tirith", shadow = true, enemy = gondor},
    }) do
        scenario("Siege: " .. case.name, function(game, save)
            local city = game.load("3c44c9")
            local box = game.load("4fde65")
            local marker = game.load("0b11f6")
            game.global.call("InitRegions")
            game.global.call("InitGrid")
            game.load("d0b340")
            game.load("976dbc")
            if case.shadow then marker.setRotation({0, 0, 180}) end
            marker.call("onLoad")
            marker.setName("custom control marker")
            city.call("onLoad")
            local function click(object, handler)
                for _, button in ipairs(object.buttons) do
                    if button.click_function == handler then
                        assert(button.function_owner == game.global)
                        game.global.call(handler, object)
                        game.wait(0.5)
                        return
                    end
                end
                error("Missing " .. handler)
            end
            local units, add = army(game, save)
            for i = 1, 5 do add(case.shadow and isengard or gondor) end
            if not case.shadow then add(leader) end
            if case.six then
                local extra = add(gondor, true)
                click(city, "StartSiege")
                assert(game.messages[#game.messages]:find(t.ru and "не более 5 отрядов (сейчас 6)" or "more than 5 Army Units (6)", 1, true))
                assert(city.getDescription() == "Stronghold;")
                for _, unit in ipairs(units) do assert(unit.getGMNotes() == "Region:Minas Tirith;") end
                extra.setGMNotes("")
            end
            local original = {}
            for _, unit in ipairs(units) do original[unit] = unit.getPosition() end
            click(city, "StartSiege")
            assert(city.getDescription() == "Stronghold;Besieged;")
            game.global.call("CalculateVictoryPoints")
            assert(game.global.getTable("VictoryPoints").Shadow == (case.shadow and 2 or 0))
            for _, unit in ipairs(units) do
                assert(unit.getGMNotes():find("Region:Minas Tirith Stronghold;", 1, true))
                assert(unit.getPosition().x ~= original[unit].x)
            end
            if case.enemy then
                local enemy = add(case.enemy, true)
                click(box, "EndSiege")
                assert(city.getDescription() == "Stronghold;Besieged;", "Exited with enemy present")
                assert(game.messages[#game.messages]:find(t.ru and "вражеские отряды (1)" or "Enemy Army Units are still present (1)", 1, true))
                enemy.setGMNotes("Region:Osgiliath;")
            end
            click(city, "EndSiege")
            assert(city.getDescription() == "Stronghold;")
            for _, unit in ipairs(units) do
                assert(unit.getGMNotes() == "Region:Minas Tirith;")
                local p = unit.getPosition()
                assert(p.x == original[unit].x and p.z == original[unit].z, "Lost return position")
            end
        end)
    end
end
