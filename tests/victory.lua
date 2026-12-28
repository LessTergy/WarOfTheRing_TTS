-- Base rules pp. 34–35, 43–44. Keep the table in phase 5 until the military check.
return function(scenario, t)
    local function count(game, text)
        local found = 0
        for _, line in ipairs(game.messages) do
            if line:find(text, 1, true) then found = found + 1 end
        end
        return found
    end

    local function setup(game)
        game.global.call("InitRegions")
        game.global.call("InitGrid")
        local panel = t.restore(game, "Panel;Round:2;Turn:2;Phase:5;Step:Phase5;Versus:1v1;")
        local sounds = {}
        game.objects[game.global.getVar("SoundCubeID")].AssetBundle = {
            playTriggerEffect = function(id) table.insert(sounds, id) end
        }
        game.wait(0.1)
        return panel, sounds
    end

    for _, active in ipairs({true, false}) do
        scenario("Politics: load active " .. tostring(active), function(game)
            local marker = game.load(active and "fc2440" or "a55f2c")
            local state = game.global.getTable("PoliticalTrack")[active and "Elves" or "Dwarves"]
            marker.call("onLoad")
            assert(state.Active == active and state.Level == 3 and not state.AtWar)
            marker.call("onCollisionEnter", {})
            assert(state.Active == active and #game.messages == 0)
            marker.setRotation({0, 135, active and 180 or 0})
            marker.call("onCollisionEnter", {})
            marker.call("onCollisionEnter", {})
            assert(state.Active ~= active and state.Level == 3 and not state.AtWar)
            assert(#game.messages == 1)
        end)
    end

    scenario("Politics: level, war and correction", function(game)
        local marker = game.load("a55f2c")
        local state = game.global.getTable("PoliticalTrack").Dwarves
        local function move(z, level)
            marker.call("onPickUp", "Blue")
            marker.setPosition({33.55, 1, z})
            marker.call("onDrop", "Blue")
            assert(state.Level == level and state.AtWar == (level == 0), "Wrong war status at " .. level)
        end
        move(1.4, 2)
        move(-2, 1)
        assert(not state.Active)
        move(-5.5, 0)
        assert(count(game, t.ru and "без активации" or "was not Active yet") == 1 and not state.Active)
        move(-2, 1)
        marker.setRotation({0, 135, 0})
        marker.call("onCollisionEnter", {})
        move(-5.5, 0)
        assert(state.Active and count(game, t.ru and "без активации" or "was not Active yet") == 1)
    end)

    local function control(game, id)
        local token = game.load(id)
        local name = token.getName()
        token.call("onLoad")
        assert(token.getName() == name, id .. " grid: " .. token.getName())
        return token
    end

    scenario("Control: translated caption, renamed marker and empty cell", function(game)
        setup(game)
        local city = control(game, "f8deb4")
        assert(city.getName() == (t.ru and "Эдорас" or "Edoras"))
        city.setName("custom")
        city.setRotation({0, 135, 180})
        city.call("onCollisionEnter", {})
        assert(city.getGMNotes() == "Region:Edoras;Control:Shadow;")
        city.setName("custom")
        city.setPosition({100, 1, 100})
        city.call("onDrop", "Red")
        game.global.call("CalculateVictoryPoints")
        assert(city.getName() == "custom" and game.global.getTable("VictoryPoints").Shadow == 1)
    end)

    for _, dropFirst in ipairs({false, true}) do
        scenario("Control: city, stronghold and liberation, drop first " .. tostring(dropFirst), function(game)
            setup(game)
            local city, fort = control(game, "f8deb4"), control(game, "0b11f6")
            local points = game.global.getTable("VictoryPoints")
            local function flip(token, angle, score)
                token.call("onPickUp", "Red")
                token.setRotation({0, 135, angle})
                if dropFirst then token.call("onDrop", "Red") end
                token.call("onCollisionEnter", {})
                if not dropFirst then token.call("onDrop", "Red") end
                assert(points.Shadow == score and points.FreePeoples == 0, "Expected " .. score .. " VP")
                local before = #game.messages
                token.call("onCollisionEnter", {})
                assert(#game.messages == before and points.Shadow == score)
            end
            flip(city, 180, 1)
            flip(fort, 180, 3)
            flip(city, 0, 2)
            flip(fort, 0, 0)
            assert(count(game, t.ru and "захват" or "Conquered") == 2 and count(game, t.ru and "освобождение" or "Unconquered") == 2)
        end)
    end

    for _, case in ipairs({{9,3}, {10,3,"Shadow",5}, {9,4,"Free Peoples",3}, {10,4,"Shadow",5}}) do
        scenario(("Military victory: %d / %d"):format(case[1], case[2]), function(game)
            local panel, sounds = setup(game)
            local function conquer(id, angle)
                local token = control(game, id)
                token.setRotation({0, 135, angle})
                token.call("onCollisionEnter", {})
            end
            -- Four strongholds and one or two cities versus one stronghold and a city or two strongholds.
            for _, id in ipairs({"0b11f6","cd5313","e6a2e7","82c274","f8deb4"}) do conquer(id, 180) end
            if case[1] == 10 then conquer("e51a43", 180) end
            conquer("b236a8", 0)
            conquer(case[2] == 4 and "7f4611" or "491fee", 0)
            local points = game.global.getTable("VictoryPoints")
            assert(points.Shadow == case[1] and points.FreePeoples == case[2])
            assert(count(game, t.ru and "Победа " or "Victory Detected") == 0 and #sounds == 0)
            t.click(panel, "Continue", "Continue")
            game.wait(0.2)
            assert(game.global.getVar("Phase") == 6)
            local label = panel.buttons[1].label
            local shadow = t.ru and "Очки Тьмы — %d из 10" or "Shadow Victory Points: %d of 10"
            local free = t.ru and "Очки Свободных народов — %d из 4" or "Free Peoples Victory Points: %d of 4"
            assert(label:find(shadow:format(case[1]), 1, true), label)
            assert(label:find(free:format(case[2]), 1, true), label)
            assert(count(game, t.ru and "Военная победа" or "Military Victory Detected") == (case[3] and 1 or 0))
            if case[3] then
                local side = case[3] == "Shadow" and "Тьмы" or "Свободных народов"
                assert(count(game, t.ru and "Военная победа " .. side or case[3] .. " Military Victory Detected") == 1)
            end
            assert(#sounds == (case[4] and 1 or 0) and sounds[1] == case[4])
        end)
    end

    local function ring(game, save)
        local _, sounds = setup(game)
        local marker = game.objects.abe1b3
        marker.call("onLoad")
        game.wait(0.1)
        local units = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
        local data = t.find(units, "912c22")
        -- The spawn controller assigns the shared UnitScript to the clone.
        local bearers = game.spawn(setmetatable({LuaScript = t.find(save.ObjectStates, "52d72d").LuaScript},
            {__index = data}))
        bearers.setPosition({26.3, 1, -8.6})
        bearers.call("onLoad")
        game.global.call("UpdateIDs")
        assert(bearers.getGMNotes() == "Region:Mount Doom 5;", bearers.getGMNotes())
        return marker, bearers, sounds
    end

    for _, corrupt in ipairs({false, true}) do
        scenario("Crack of Doom: corruption " .. (corrupt and 12 or 11), function(game, save)
            local marker, bearers, sounds = ring(game, save)
            marker.setPosition({corrupt and 24.26 or 22.68, 1, 24.15})
            bearers.call("onPickUp", "Blue")
            bearers.setPosition({25.1, 1, -8.6})
            bearers.call("onDrop", "Blue")
            assert(game.global.getVar("Phase") == 5)
            assert(count(game, t.ru and (corrupt and "Победа Тьмы" or "Победа Свободных народов")
                or (corrupt and "Shadow Victory Detected" or "Free Peoples Victory Detected")) == 1)
            marker.call("onCollisionEnter", {})
            assert(count(game, t.ru and "Победа " or "Victory Detected") == 1 and #sounds == 1 and sounds[1] == (corrupt and 38 or 39))
        end)
    end

    for _, corrupt in ipairs({false, true}) do
        scenario("Ring victory precedes military check, corrupted " .. tostring(corrupt), function(game, save)
            local marker, bearers = ring(game, save)
            local panel = game.objects[t.panelId]
            if corrupt then
                game.objects.d0b340.setPosition({-16.68, 1, -22.65})
                marker.setPosition({24.26, 1, 24.15})
                marker.call("onCollisionEnter", {})
            else
                game.objects["976dbc"].setPosition({-7.2, 1, -23.65})
                bearers.call("onPickUp", "Blue")
                bearers.setPosition({25.1, 1, -8.6})
                bearers.call("onDrop", "Blue")
            end
            assert(count(game, t.ru and "Победа " or "Victory Detected") == 1)
            t.click(panel, "Continue", "Continue")
            game.wait(0.2)
            assert(game.global.getVar("Phase") == 6 and count(game, t.ru and "Победа " or "Victory Detected") == 1)
            t.click(panel, "Continue", "Continue")
            assert(panel.getVar("NextStep") == "EndTurn")
        end)
    end

    scenario("Corruption: correction and return to 12", function(game, save)
        local marker, _, sounds = ring(game, save)
        for i, x in ipairs({24.26, 22.68, 24.26}) do
            marker.call("onPickUp", "Red")
            marker.setPosition({x, 1, 24.15})
            marker.call("onDrop", "Red")
            marker.call("onCollisionEnter", {})
            game.wait(0.6)
            assert(#sounds == (i == 3 and 2 or 1))
        end
        assert(count(game, t.ru and "Победа Тьмы" or "Shadow Victory Detected") == 2)
    end)

    for _, collisionFirst in ipairs({true, false}) do
        scenario("Corruption outside Crack: collision first " .. tostring(collisionFirst), function(game, save)
            local marker, _, sounds = ring(game, save)
            marker.setPosition({22.68, 1, 24.15})
            marker.call("onPickUp", "Red")
            marker.setPosition({24.26, 1, 24.15})
            if collisionFirst then marker.call("onCollisionEnter", {}) end
            marker.call("onDrop", "Red")
            assert(count(game, t.ru and "Победа Тьмы" or "Shadow Victory Detected") == 1, "Missing immediate Shadow victory")
            marker.call("onCollisionEnter", {})
            marker.call("onCollisionEnter", {})
            game.wait(0.6)
            assert(count(game, t.ru and "Победа " or "Victory Detected") == 1 and #sounds == 1 and sounds[1] == 38)
            assert(count(game, t.ru and "с 11 на 12" or "from 11 to 12") == 1 and game.global.getVar("Phase") == 5)
        end)
    end
end
