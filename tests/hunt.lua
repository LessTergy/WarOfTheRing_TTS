-- Base rules, pp. 18–19, 37–43. Exercise the pad, the Shadow roller and the bag.
local padId, zoneId, progressId = "dcf102", "b06145", "6b62ef"
local shadowRoller, freeRoller = "92a611", "4b6f4c"
local keeperCard, narya, nenya, vilya = "43b95c", "76c749", "934aa8", "03d817"

return function(scenario, t)
    scenario("Hunt Pool: empty, return and draw again", function(game, save)
        local pool = game.load("002387")
        local tiles = t.find(save.ObjectStates, "002387").ContainedObjects
        local wanted = t.find(tiles, "9ec4f1")
        local ready, drawn, shuffled = false, nil, 0
        game.load("c35be9").setVar("Scream", "Never")
        function pool.getQuantity() return ready and 1 or 0 end
        function pool.shuffle() shuffled = shuffled + 1 end
        function pool.putObject(tile)
            assert(tile.getGUID() == wanted.GUID and not ready)
            ready = true
        end
        function pool.takeObject(params)
            assert(ready)
            drawn = game.spawn(wanted)
            drawn.setPosition(params.position)
            ready = false
            return drawn
        end
        pool.getVar("Player").Blue.pingTable = function() end
        pool.call("onLoad")
        local button = t.ru and "Взять жетон" or "Draw Tile"
        t.click(pool, button, "DrawHuntTile")
        assert(not drawn and shuffled == 0 and game.messages[#game.messages] ==
            (t.ru and "Мешок Охоты пуст." or "Hunt Pool is empty."))
        local tile = game.spawn(wanted)
        for i = 1, 2 do
            pool.putObject(tile)
            t.click(pool, button, "DrawHuntTile")
            game.wait(0.3)
            assert(drawn.getGUID() == wanted.GUID and drawn.getPosition().x == -37.5 and shuffled == i)
            tile = drawn
        end
    end)

    local function setup(game, save, description)
        t.loadDice(game, save)
        local panel = description and t.restore(game, description) or game.load(t.panelId)
        local components = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
        local bearers = game.spawn(t.find(components, "912c22"))
        local marker = game.load(progressId)
        local pad = game.load(padId)
        local zone = game.load(zoneId)
        local contents = {}
        function zone.getObjects() return contents end
        game.physics.cast = function() return {} end
        game.global.call("InitRegions")
        game.global.call("UpdateIDs")
        local ids = game.global.call("GetIDs")
        local current = game.objects[ids.FreePeoplesActionDice[1]]
        function current.getRotationValue() return "Character Action" end
        bearers.setGMNotes("Region:Minas Morgul;")
        local roller = game.load(shadowRoller)
        game.load(freeRoller)
        roller.UI = { setAttribute = function() end }
        roller.setVar("SIDE_SA", true)
        roller.setVar("COLOURS", roller.getVar("COLOURS_SA"))
        local function move()
            pad.call("onCollisionEnter", { collision_object = current })
        end
        local function eyes(count)
            for i = 1, count do
                local eye = game.objects[ids.ShadowActionDice[i]]
                function eye.getRotationValue() return "Eye" end
                table.insert(contents, eye)
            end
        end
        return { move = move, eyes = eyes, marker = marker, die = current, bearers = bearers,
            roller = roller, contents = contents, ids = ids, panel = panel }
    end

    scenario("Dice: repeated Hunt, used box and Anniversary replacement after rename", function(game, save)
        local h = setup(game, save)
        local die = h.die
        die.setName("custom")
        local zone = game.objects[zoneId]
        game.global.setVar("Scripting", true)
        game.global.setVar("Phase", 5)
        local used, box = game.load("028249"), game.load("46d2fc")
        for _ = 1, 2 do
            game.global.getVar("onObjectEnterZone")(zone, die)
            assert(die.getGMNotes() == "HuntBox;")
            game.global.getVar("onObjectLeaveZone")(zone, die)
            assert(die.getGMNotes() == "")
            used.call("onCollisionEnter", {collision_object = die})
            local count = #game.messages
            used.call("onCollisionEnter", {collision_object = die})
            assert(die.getGMNotes() == "Played;" and #game.messages == count)
            box.call("onCollisionEnter", {collision_object = die})
            assert(die.getGMNotes() == "")
        end
        local prefs = game.load("c35be9")
        prefs.getTable("Settings").DiceType = "Anniversary"
        local bag = game.load("0e5fd1")
        local model = t.find(t.find(save.ObjectStates, "0e5fd1").ContainedObjects, "b12343")
        die.type = "Dice"
        function bag.getObjects() return {{guid = model.GUID, description = model.Description}} end
        function bag.putObject(obj) assert(obj == die) game.objects[obj.getGUID()] = nil end
        function bag.takeObject(args)
            assert(args.guid == model.GUID)
            local obj = game.spawn(model)
            obj.type = "Dice"
            function obj.getRotationValues() return {{value = "Character Action", rotation = {10, 0, 20}}} end
            return obj
        end
        local thread = coroutine.create(prefs.getVar("TryUpdateDiceObject"))
        assert(coroutine.resume(thread, die))
        assert(coroutine.resume(thread))
        local ok, replacement = coroutine.resume(thread)
        assert(ok and replacement.rotation[1] == 10 and replacement.rotation[3] == 20)
        game.global.call("UpdateIDs")
        local ids = game.global.call("GetIDs")
        assert(ids.FreePeoplesActionDice[1] == model.GUID and #ids.FreePeoplesActionDice == 6)
    end)

    dofile("tests/special_dice.lua")(scenario, t, setup)

    scenario("Hunt: revealed Fellowship cannot move", function(game, save)
        local h = setup(game, save)
        h.marker.setRotation({0, 180, 180})
        h.move()
        assert(not h.marker.position and not h.die.position and h.roller.getVar("CURRENT_PANEL") == "")
        assert(game.messages[#game.messages]:find((t.ru and "не может двигаться" or "cannot move while revealed")))
    end)

    scenario("Hunt: previous moves only, thresholds 6 through 2", function(game, save)
        local h = setup(game, save)
        h.eyes(1)
        table.insert(h.contents, h.die)
        for previous = 0, 5 do
            local x = h.marker.getPosition().x
            h.move()
            assert(math.abs(h.marker.getPosition().x - x - 1.6) < 0.001)
            assert(h.die.position == h.panel.getTable("Spots").FreePeoplesHuntBoxDice[1])
            assert(h.roller.getVar("CURRENT_PANEL") == "Hunt")
            assert(h.roller.getVar("ROLL_COUNT") == 1)
            local target = math.max(2, 6 - previous)
            assert(h.roller.getVar("ROLL_TO_HIT") == target and h.roller.getVar("REROLL_TO_HIT") == target)
            if previous < 5 then
                local die = game.objects[h.ids.FreePeoplesActionDice[previous + 2]]
                function die.getRotationValue() return "Character Action" end
                table.insert(h.contents, die)
            end
        end
    end)

    scenario("Hunt: six Eyes, two Nazgul, army and stronghold", function(game, save)
        local h = setup(game, save)
        h.eyes(6)
        local units = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
        local nazgul = t.find(units, "1b28a5")
        local function place(unit)
            unit.setGMNotes("Region:Minas Morgul;")
        end
        place(game.spawn(nazgul))
        place(game.spawn({ GUID = "test02", Name = nazgul.Name, Description = nazgul.Description }))
        h.move()
        assert(h.roller.getVar("ROLL_COUNT") == 5)
        assert(h.roller.getVar("REROLL_COUNT") == 2, "Two Nazgul grant only one reroll")
        place(game.spawn(t.find(units, "0b86b6")))
        h.move()
        assert(h.roller.getVar("REROLL_COUNT") == 3)
    end)

    scenario("Hunt: Shadow roller works without Free Peoples roller", function(game, save)
        local h = setup(game, save)
        game.objects[freeRoller] = nil
        h.eyes(1)
        h.move()
        assert(h.roller.getVar("ROLL_COUNT") == 1)
    end)

    scenario("Hunt: missing Shadow roller does not strand the die", function(game, save)
        local h = setup(game, save)
        game.objects[shadowRoller] = nil
        h.eyes(1)
        h.move()
        assert(h.marker.position and h.die.position)
    end)

    scenario("Hunt: empty box never selects a zero-dice roll", function(game, save)
        local h = setup(game, save)
        h.move()
        assert(h.marker.position and h.die.position and h.roller.getVar("CURRENT_PANEL") == "")
    end)

    scenario("Hunt: Dale and Dimrill Dale are separate regions", function(game, save)
        local h = setup(game, save)
        h.eyes(1)
        h.bearers.setGMNotes("Region:Dale;")
        local army = game.spawn(t.find(t.find(save.ObjectStates, "0e5fd1").ContainedObjects, "0b86b6"))
        army.setGMNotes("Region:Dimrill Dale;")
        h.move()
        assert(h.roller.getVar("REROLL_COUNT") == 0)
        army.setGMNotes("Region:Dale;")
        h.move()
        assert(h.roller.getVar("REROLL_COUNT") == 1)
    end)

    scenario("Hunt: a Shadow die cannot move the Fellowship", function(game, save)
        local h = setup(game, save)
        local die = game.objects[h.ids.ShadowActionDice[1]]
        game.objects[padId].call("onCollisionEnter", { collision_object = die })
        assert(not h.marker.position and not die.position)
    end)

    scenario("Hunt: ignore a non-die in the Hunt Box", function(game, save)
        local h = setup(game, save)
        h.eyes(1)
        table.insert(h.contents, game.load("abe1b3"))
        h.move()
        assert(h.roller.getVar("ROLL_COUNT") == 1 and h.roller.getVar("ROLL_TO_HIT") == 6)
    end)

    scenario("Hunt: Mordor attempt and manual tile draw leave movement to players", function(game, save)
        local h = setup(game, save)
        h.bearers.setGMNotes("Region:Mount Doom 1;")
        h.eyes(3)
        local bag = game.load("002387")
        game.load("c35be9").setVar("Scream", "Never")
        local draws, shuffles = 0, 0
        function bag.getQuantity() return 1 - draws end
        function bag.shuffle() shuffles = shuffles + 1 end
        function bag.takeObject() draws = draws + 1 end
        bag.getVar("Player").Blue.pingTable = function() end
        bag.call("onLoad")
        h.move()
        assert(h.die.position and h.roller.getVar("CURRENT_PANEL") == "" and draws == 0)
        t.click(bag, t.ru and "Взять жетон" or "Draw Tile", "DrawHuntTile")
        game.wait(0.3)
        assert(shuffles == 1 and draws == 1)
        t.button(bag, t.ru and "Взять жетон" or "Draw Tile")
        -- A Stop tile needs no rollback. The pad never advances either piece here.
        assert(not h.marker.position and not h.bearers.position)
    end)

    local function keeperEye(game, save, id)
        local die = game.objects[id] or game.load(id)
        for _, face in ipairs(t.find(save.ObjectStates, id).RotationValues) do
            if face.Value:find("Eye") then
                function die.getRotationValue() return face.Value end
                return die
            end
        end
        error("Missing Eye on " .. id)
    end

    scenario("Keeper Eye adds a Hunt die without lowering the threshold", function(game, save)
        local h = setup(game, save)
        h.eyes(1)
        table.insert(h.contents, keeperEye(game, save, nenya))
        h.move()
        assert(h.roller.getVar("ROLL_COUNT") == 2 and h.roller.getVar("ROLL_TO_HIT") == 6)
    end)

    -- LoME pp. 7–11, 20. Recover dice before testing the actual Phase 3 allocation.
    local cases = {
        { name = "base empty" },
        { name = "base movement", moved = true },
        { name = "first turn", turn = 1, keeper = true, receive = true },
        { name = "empty", keeper = true },
        { name = "Narya Eye", keeper = true, eye = narya },
        { name = "Nenya Eye + Remove", keeper = true, eye = nenya },
        { name = "Vilya Eye + Remove", keeper = true, eye = vilya },
        { name = "movement", keeper = true, moved = true, receive = true },
        { name = "Narya used for movement", keeper = true, moved = true, useRing = true, receive = true },
        { name = "movement and Eye", keeper = true, eye = nenya, moved = true, receive = true },
        { name = "removed Narya on first turn", turn = 1, keeper = true, removed = true },
        { name = "new guide after movement", keeper = true, changed = true, moved = true },
        { name = "Eye removed with Gandalf the White", eye = vilya, white = true },
    }
    for _, case in ipairs(cases) do
        scenario("Hunt allocation: " .. case.name, function(game, save)
            t.loadDice(game, save)
            game.load(t.ringBearers)
            local guide = case.keeper and game.load(keeperCard)
            if guide then guide.setName("") end
            local ring = case.keeper and not case.removed and game.load(narya)
            local turn = case.turn or 2
            local panel = t.restore(game, ("Panel;Round:%d;Turn:%d;Phase:0;Step:Phase1;Versus:1v1;%s")
                :format(turn, turn, (case.keeper or case.eye) and "LoME;" or ""))
            local ids = game.global.call("GetIDs")
            local die = case.useRing and ring or game.objects[ids.FreePeoplesActionDice[1]]
            function die.getRotationValue() return "Character" end
            local box = {}
            if case.eye then table.insert(box, {hit_object = keeperEye(game, save, case.eye)}) end
            if case.moved then table.insert(box, {hit_object = die}) end
            local removed
            if case.white then
                local units = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
                game.spawn(t.find(units, "da86b4")).setPosition({4.45, 1.76, 8})
                game.load("416864").putObject = function(object)
                    removed = object
                    game.objects[object.getGUID()] = nil
                end
            end
            game.physics.cast = function(params)
                if params.origin[1] == -31.66 and params.origin[3] == -20.80 then return box end
                if guide and params.origin[1] == 32.9 then return {{hit_object = guide}} end
                return {}
            end
            game.wait(0.1)
            if case.changed then
                assert(game.global.call("DetectGuide") == guide.getName())
                guide = game.load(t.gandalf)
            end
            t.click(panel, "Perform Phase 1:\nRecover Action Dice and\nDraw Event Cards.", "PerformPhase1")
            game.wait(2)
            local spots = panel.getTable("Spots")
            if case.white then
                assert(removed == box[1].hit_object and not removed.position, "Removed Eye moved back to the table")
            end
            local received = false
            for _, position in ipairs(spots.FreePeoplesDiceBox) do
                if ring and ring.position == position then received = true end
            end
            panel.setVar("NextStep", "Phase3")
            panel.setVar("Step", "")
            game.wait(0.1)
            local moved = case.moved == true
            local expected = moved and "Minimum: 1, Maximum: 1" or "Minimum: 0, Maximum: 1"
            if t.ru then expected = "Минимум — " .. (moved and 1 or 0) .. ", максимум — 1" end
            local label = panel.buttons[2].label
            assert(label:find(expected, 1, true), label)
            if moved then assert(label:find(t.ru and "вернули из ячейки Охоты 1 кубик" or "recovered 1 ", 1, true), label) end
            local shadow = game.objects[ids.ShadowActionDice[1]]
            assert((shadow.position == spots.ShadowHuntBoxDice[1]) == moved)
            assert(received == (case.receive == true), "Wrong Narya allocation")
        end)
    end
end
