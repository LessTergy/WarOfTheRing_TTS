-- Base rules, pp. 18–19, 37–43. Exercise the pad, the Shadow roller and the bag.
local padId, zoneId, progressId = "dcf102", "b06145", "6b62ef"
local shadowRoller, freeRoller = "92a611", "4b6f4c"

return function(scenario, t)
    local function setup(game, save)
        t.loadDice(game, save)
        local panel = game.load(t.panelId)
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

    scenario("Hunt: revealed Fellowship cannot move", function(game, save)
        local h = setup(game, save)
        h.marker.setRotation({0, 180, 180})
        h.move()
        assert(not h.marker.position and not h.die.position and h.roller.getVar("CURRENT_PANEL") == "")
        assert(game.messages[#game.messages]:find("cannot move while revealed"))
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
        t.click(bag, "Draw Tile", "DrawHuntTile")
        game.wait(0.3)
        assert(shuffles == 1 and draws == 1)
        t.button(bag, "Draw Tile")
        -- A Stop tile needs no rollback. The pad never advances either piece here.
        assert(not h.marker.position and not h.bearers.position)
    end)

    for _, moved in ipairs({false, true}) do
        scenario("Hunt allocation without companions, previous move " .. tostring(moved), function(game, save)
            t.loadDice(game, save)
            game.load(t.ringBearers)
            local panel = t.restore(game, "Panel;Round:2;Turn:2;Phase:0;Step:Phase1;Versus:1v1;")
            local ids = game.global.call("GetIDs")
            local die = game.objects[ids.FreePeoplesActionDice[1]]
            function die.getRotationValue() return "Character Action" end
            game.physics.cast = function(params)
                if moved and params.origin[1] == -31.66 and params.origin[3] == -20.80 then
                    return {{hit_object = die}}
                end
                return {}
            end
            game.wait(0.1)
            t.click(panel, "Perform Phase 1:\nRecover Action Dice and\nDraw Event Cards.", "PerformPhase1")
            game.wait(2)
            panel.setVar("NextStep", "Phase3")
            panel.setVar("Step", "")
            game.wait(0.1)
            local expected = moved and "Minimum: 1, Maximum: 1" or "Minimum: 0, Maximum: 1"
            assert(panel.buttons[2].label:find(expected, 1, true), panel.buttons[2].label)
            local shadow = game.objects[ids.ShadowActionDice[1]]
            assert((shadow.position == panel.getTable("Spots").ShadowHuntBoxDice[1]) == moved)
        end)
    end
end
