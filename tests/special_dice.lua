-- Phase 4 uses physical dice. The player moves unwanted results to the used area.
return function(scenario, t, setup)
    local function prepare(game, save)
        local h = setup(game, save, "Panel;Round:2;Turn:2;Phase:4;Step:Phase4;Versus:1v1;LoME;WoME;KoME;")
        game.wait(0.1)
        local spots = h.panel.getTable("Spots")
        local dice = {}
        local units = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
        function h.unit(id)
            local unit = game.spawn(t.find(units, id))
            unit.setPosition({4, 1, 8})
            return unit
        end
        function h.add(id, result)
            local die = game.objects[id] or game.load(id)
            for index, face in ipairs(t.find(save.ObjectStates, id).RotationValues) do
                if face.Value == result then
                    function die.getRotationValue() return result end
                    function die.getValue() return index end
                    local rolls = 0
                    function die.randomize()
                        rolls = rolls + 1
                        die.resting = rolls == 2
                    end
                    die.side = die.getDescription():find("Shadow;") and "Shadow" or "FreePeoples"
                    table.insert(dice, die)
                    die.setPosition(spots[die.side .. "DiceBox"][#dice])
                    return die
                end
            end
            error("Missing " .. result .. " on " .. id)
        end
        function h.inZone(die, zone)
            for _, position in ipairs(spots[die.side .. zone]) do
                if position == die.position then return true end
            end
            return false
        end
        function h.discard(die)
            die.setPosition(game.objects[h.ids[die.side .. "UsedDiceArea"]].getPosition())
        end
        -- Derive both physics hits and the pad's zone from the actual placements.
        game.physics.cast = function(params)
            local hits = {}
            local p = params.origin
            for _, die in ipairs(dice) do
                local pos = die.getPosition()
                if math.abs(pos.x - (p.x or p[1])) <= params.size[1] / 2
                    and math.abs(pos.z - (p.z or p[3])) <= params.size[3] / 2 then
                    table.insert(hits, {hit_object = die})
                end
            end
            return hits
        end
        function h.roll()
            game.global.call("UpdateIDs")
            t.click(h.panel, "Perform Phase 4:\nRoll Action Dice.", "PerformPhase4")
            game.wait(1)
            for _, die in ipairs(dice) do assert(die.resting, die.getName()) end
        end
        function h.checkHunt(expected)
            for _, die in ipairs(dice) do
                if h.inZone(die, "HuntBoxDice") then table.insert(h.contents, die) end
            end
            assert(#h.contents == expected)
            h.move()
            assert(h.roller.getVar("ROLL_COUNT") == expected)
        end
        function h.gather()
            game.global.call("UpdateIDs")
            h.panel.getVar("startLuaCoroutine")(h.panel, "GatherActionDiceCoroutine")
            game.wait(0.5)
        end
        return h
    end

    for _, shadow in ipairs({false, true}) do
        scenario("Keeper Eye target, Shadow Eye " .. tostring(shadow), function(game, save)
            local h = prepare(game, save)
            local keeper = h.add("934aa8", "Eye + Remove")
            local other = shadow and h.add(h.ids.ShadowActionDice[1], "Eye")
            local targets = {}
            local call = game.global.call
            function game.global.call(name, args)
                if name == "SetDiceFace" then
                    assert(args.Dice and args.Value == "Eye", "Missing Eye target")
                    targets[args.Dice] = (targets[args.Dice] or 0) + 1
                end
                return call(name, args)
            end
            h.roll()
            assert(targets[keeper] == 1 and (not shadow or targets[other] == 1), "Wrong Eye target")
            h.checkHunt(shadow and 2 or 1)
        end)
    end

    -- LoME pp. 7–11. Keep one Eye, even when the other die offers an action.
    for _, pair in ipairs({
        {"Free Peoples", "934aa8", "03d817", "4bd72b", "070f3d"},
        {"Shadow", "e7073a", "c9cad9", "0155a6", "a9ca55"},
    }) do
        for _, result in ipairs({"Eye + Remove", "Muster"}) do
            scenario("LoME " .. pair[1] .. ": Eye and " .. result, function(game, save)
                local h = prepare(game, save)
                h.unit(pair[4])
                h.unit(pair[5])
                local eye = h.add(pair[2], "Eye + Remove")
                local other = h.add(pair[3], result)
                h.roll()
                assert(h.inZone(eye, "HuntBoxDice"))
                assert(h.inZone(other, result == "Muster" and "DiceBox" or "HuntBoxDice"))
                h.discard(result == "Muster" and other or eye)
                h.checkHunt(1)
                h.gather()
                assert(h.inZone(eye, "DiceBox") and h.inZone(other, "DiceBox"))
            end)
        end
    end

    -- WoME pp. 8–9. Only recovery changes the pool.
    for _, side in ipairs({"Shadow", "FreePeoples"}) do
        scenario("WoME " .. side .. ": first and last faction", function(game, save)
            local h = prepare(game, save)
            local card = game.load(side == "Shadow" and "a2b0b2" or "43848f")
            local second = game.load(side == "Shadow" and "c877f9" or "114a7d")
            local die = h.add(side == "Shadow" and "4be61d" or "4f5c6e", "Recruit Faction")
            card.setRotation({0, 0, 0})
            second.setRotation({0, 0, 0})
            h.gather()
            assert(h.inZone(die, "DiceOut"))
            card.setRotation({0, 0, 180})
            assert(h.inZone(die, "DiceOut"))
            h.gather()
            assert(h.inZone(die, "DiceBox"))
            h.roll()
            second.setRotation({0, 0, 180})
            card.setRotation({0, 0, 0})
            h.gather()
            assert(h.inZone(die, "DiceBox"))
            second.setRotation({0, 0, 0})
            assert(h.inZone(die, "DiceBox"))
            h.gather()
            assert(h.inZone(die, "DiceOut"))
        end)
    end

    -- KoME pp. 6, 15, 17–18. Shadow discards first. Special expansion dice stay.
    for _, discardEye in ipairs({true, false}) do
        scenario("KoME discard " .. (discardEye and "ruler Eye" or "ordinary action"), function(game, save)
            local h = prepare(game, save)
            h.unit("c4c009")
            local brand = h.unit("3d983d")
            function brand.setColorTint() end
            game.global.call("UpdateIDs")
            game.global.setVar("PlaySound", function() end)
            game.load("3caf09").call("WhiteBrand")
            brand.setName("")
            assert(brand.getDescription():find("RulerState:Awakened;"))
            h.unit("0155a6")
            game.load("a2b0b2").setRotation({0, 0, 180})
            local ruler = h.add("829a12", "Eye")
            local ordinary = h.add(h.ids.ShadowActionDice[1], "Eye")
            local action = h.add(h.ids.ShadowActionDice[2], "Event Action")
            local minion = h.add("e7073a", "Muster")
            local faction = h.add("4be61d", "Recruit Faction")
            local free = h.add("e506d1", "Event Action")
            h.roll()
            assert(h.inZone(ruler, "HuntBoxDice") and h.inZone(ordinary, "HuntBoxDice"))
            assert(h.inZone(action, "DiceBox") and h.inZone(free, "DiceBox"))
            h.discard(discardEye and ruler or action)
            h.discard(free)
            assert(h.inZone(ordinary, "HuntBoxDice") and h.inZone(ruler, "HuntBoxDice") ~= discardEye)
            assert(h.inZone(action, "DiceBox") == discardEye)
            assert(h.inZone(minion, "DiceBox") and h.inZone(faction, "DiceBox"))
            h.checkHunt(discardEye and 1 or 2)
            h.gather()
            for _, die in ipairs({ruler, ordinary, action, minion, faction, free}) do
                assert(h.inZone(die, "DiceBox"), die.getName())
            end
        end)
    end
end
