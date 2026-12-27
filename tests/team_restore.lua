local yellow, green = "71d77a", "588435"

local function addZone(game, guid)
    local zone = game.load(guid)
    function zone.getObjects() return {} end
end

return function(scenario, t, prepareDraw, performDraw, phaseOne)
    local function chooseEvents(game, panel, mode)
        if mode == "1v1" then return end
        local colors = mode == "2v2" and {"Blue", "Green", "Red", "Yellow"} or {"Red", "Yellow"}
        for _, color in ipairs(colors) do
            t.click(panel, "Draw\nCharacter\nEvent\nCard", "DrawCharacter", color)
            game.wait(0.1)
        end
    end

    local function advance(game, panel, mode, turn)
        assert(game.global.getVar("Phase") == 5)
        assert(game.global.getVar("WarriorsOfMiddleEarth"))
        for _ = 1, 2 do
            t.click(panel, "Continue", "Continue")
            game.wait(0.1)
        end
        performDraw(game, panel, mode, turn)
        chooseEvents(game, panel, mode)
        assert(game.global.getVar("Phase") == 2)
    end

    local function checkCopy(save, description, mode, turn, legacy)
        local copy = t.newTable(save)
        local hands, factions = prepareDraw(copy, save)
        if mode ~= "1v1" then addZone(copy, yellow) end
        if mode == "2v2" then addZone(copy, green) end
        -- Existing cards are already in the zone. No enter event on restore.
        local red, cards = copy.objects["822861"], {}
        for _, id in ipairs({"8c377e", "f8a472"}) do
            local deck = t.find(save.ObjectStates, id)
            for i = 1, (id == "8c377e" and 5 or 4) do
                table.insert(cards, copy.spawn(deck.ContainedObjects[i]))
            end
        end
        function red.getObjects() return cards end
        if legacy then description = description:gsub("Versus:.-;", "") end
        local panel = t.restore(copy, description)
        copy.wait(0.1)
        assert(panel.getDescription():find("Versus:" .. mode .. ";", 1, true), "Mode not restored")
        assert(copy.global.getVar("Turn") == turn and copy.global.getVar("Round") == turn)
        assert(#cards == 9)
        if mode == "1v1" then
            assert(#red.buttons == 0)
        else
            local warning = red.buttons[#red.buttons].label
            assert(warning:find(t.ru and "карты событий (1)" or "Discard 1 Event", 1, true) and warning:find(t.ru and "карты фракций (1)" or "Discard 1 Faction", 1, true))
        end
        assert(#factions == 0)
        for color, cards in pairs(hands) do
            assert(#cards == 0, "Repeated draw on load")
            local paired = mode == "2v2" or (mode == "1v2" and (color == "Red" or color == "Yellow"))
            assert(panel.call("IsTeamPlayer", { color = color }) == paired)
        end
        advance(copy, panel, mode, turn + 1)
        return hands, factions, copy
    end

    for _, mode in ipairs({"1v1", "1v2", "2v2"}) do
        scenario("Phase 5 copies, turns 1 and 2 " .. mode, function(game, save)
            local panel, hands, factions = phaseOne(game, save, mode, false, 1, true)
            for turn = 1, 2 do
                panel.setVar("NextStep", "Phase5")
                panel.setVar("Step", "")
                game.wait(0.1)
                local original = panel.getDescription()
                local before = {}
                for color, cards in pairs(hands) do before[color] = #cards end
                advance(game, panel, mode, turn + 1)
                for _, legacy in ipairs({false, true}) do
                    local dealt, drawn, copy = checkCopy(save, original, mode, turn, legacy)
                    for color, cards in pairs(hands) do
                        assert(#dealt[color] == #cards - before[color])
                        for i, card in ipairs(dealt[color]) do
                            assert(card.kind == cards[before[color] + i].kind)
                        end
                    end
                    assert(#drawn == 2 and drawn[1] == factions[#factions - 1] and drawn[2] == factions[#factions])
                    for _, id in ipairs({"74461e", "a25766"}) do
                        assert(copy.objects[id].getPosition().x == game.objects[id].getPosition().x)
                    end
                end
            end
        end)
    end

    scenario("Ambiguous legacy hands pause before resuming", function(game)
        addZone(game, green)
        local description = "Panel;Round:2;Phase:4;Turn:2;Step:Phase5;WoME;"
        local panel = t.restore(game, description)
        game.wait(0.2)
        assert(#game.steps == 0 and panel.getDescription() == description)
        t.click(panel, "2v2", "Restore2v2")
        game.wait(0.1)
        assert(game.global.getVar("Phase") == 5 and game.objects[green])
        assert(panel.getDescription():find("Versus:2v2;", 1, true))
    end)

    scenario("Unknown mode pauses before a draw and resumes once", function(game, save)
        local hands, factions = prepareDraw(game, save)
        local panel = t.restore(game, "Panel;Round:1;Phase:0;Turn:1;Step:Phase1;Versus:unknown;WoME;")
        game.wait(0.1)
        assert(#game.steps == 0 and #factions == 0 and #hands.Red == 0)
        t.click(panel, "1v1", "Restore1v1")
        panel.call("Restore2v2")
        game.wait(0.1)
        assert(#game.steps == 1 and #factions == 0)
        t.click(panel, "Perform Phase 1:\nRecover Action Dice and\nDraw Event Cards.", "PerformPhase1")
        game.wait(2)
        assert(#hands.Blue == 2 and #hands.Red == 2 and #hands.Green == 0 and #hands.Yellow == 0)
        assert(#factions == 2)
    end)

    scenario("Start Turn reload keeps counters and flags", function(game)
        local flags = "LoME;WoME;KoME;TFoE;BotF;HftR;"
        local panel = t.restore(game, "Panel;Round:5;Phase:0;Turn:2;Step:StartTurn;Versus:1v2;" .. flags)
        game.wait(0.1)
        t.button(panel, "Start Turn 2")
        assert(game.global.getVar("Round") == 5 and panel.getDescription():find(flags, 1, true))
        assert(panel.call("IsTeamPlayer", { color = "Red" }))
    end)

    scenario("Legacy Compact Basic keeps the duel layout", function(game)
        local panel = t.restore(game, "Panel;Round:3;Phase:0;Turn:0;Step:BasicMenu;Compact;")
        game.wait(0.1)
        t.button(panel, "Basic Scripts:")
        assert(game.global.getVar("CompactMode") and not panel.call("IsTeamPlayer", {color = "Red"}))
        assert(panel.getDescription():find("Versus:1v1;", 1, true))
    end)
end
