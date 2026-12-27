return function(scenario, t)
    scenario("Setup: cities, Treebeard and four guide choices", function(game)
        local panel = t.restore(game, "Panel;Round:0;Phase:0;Turn:0;Step:TheFateOfEreborMenu;Versus:1v1;LoME;TFoE;")
        game.wait(0.1)
        t.click(panel, "Included: New Cities", "ToggleNewCities")
        game.wait(0.1)
        t.click(panel, t.ru and "Выкл. Новые города" or "Excluded: New Cities", "ToggleNewCities")
        game.wait(0.1)
        t.click(panel, "Continue", "Continue")
        game.wait(0.1)
        t.click(panel, t.ru and "Новый Древобород" or "Revised Treebeard", "SelectAddTreebeard")
        game.wait(0.1)
        t.button(panel, t.ru and "Выбрано — Новый Древобород" or "Selected: Revised Treebeard")
        t.click(panel, t.ru and "Без Древоборода" or "No Treebeard", "SelectNoTreebeard")
        game.wait(0.1)
        t.click(panel, "Continue", "TreebeardMenuNext")
        for _, guide in ipairs({
            {"ChooseKeeperOfNarya", "Gandalf the Grey: Keeper of Narya*", "Гэндальф Серый — хранитель Нарьи*"},
            {"ChooseRangerOfTheNorth", "Strider: Ranger of the North", "Бродяжник — следопыт Севера"},
            {"ChooseDunadan", "Strider: Dunadan*", "Бродяжник — дунадан*"},
            {"ChooseTheGreyWanderer", "Gandalf the Grey: The Grey Wanderer", "Гэндальф Серый — Серый Странник"},
        }) do
            game.wait(0.1)
            t.click(panel, guide[t.ru and 3 or 2], guide[1])
            assert(panel.getVar("NextStep") == "StartingGuideMenu")
        end
        game.wait(0.1)
        t.click(panel, "Continue", "Continue")
        assert(panel.getVar("NextStep") == "SetupExpansions")
    end)

    local expansions = {
        {"LoME", "Lords of Middle-Earth", "Владыки Средиземья"},
        {"WoME", "Warriors of Middle-Earth", "Воины Средиземья"},
        {"KoME", "Kings of Middle-Earth", "Короли Средиземья"},
        {"BotF", "The Breaking of the Fellowship", "Распад Братства"},
        {"HftR", "The Hunt for the Ring", "Охота за Кольцом"},
        {"TFoE", "The Fate of Erebor", "Судьба Эребора"},
    }
    for _, choice in ipairs({"1v1", "1v1Compact", "1v2", "2v2"}) do
        scenario("Setup: reselect players and toggle all expansions " .. choice, function(game)
            for _, id in ipairs({"588435", "71d77a", "c6a821", "a3fdbb", "c2de22", "039537"}) do
                game.load(id).destruct = function() game.objects[id] = nil end
            end
            local panel = t.restore(game, "Panel;Round:0;Phase:0;Turn:0;Step:PlayersMenu;Versus:1v1;")
            game.wait(0.1)
            for _, mode in ipairs({"2v2", "1v1Compact", choice, choice}) do
                t.click(panel, t.labels[mode], "Choose" .. mode)
                game.wait(0.1)
            end
            local mode = choice:sub(1, 3)
            t.click(panel, (t.ru and "Далее (" or "Continue (") .. mode .. ")", "Continue")
            game.wait(0.1)
            assert(game.global.getVar("CompactMode") == (choice == "1v1Compact"))
            assert((game.objects["588435"] ~= nil) == (mode == "2v2"))
            assert((game.objects["71d77a"] ~= nil) == (mode ~= "1v1"))
            for _, option in ipairs(expansions) do
                local name = t.ru and option[3] .. " (" .. option[1] .. ")" or option[2]
                local off = (t.ru and "Выкл. " or "Excluded: ") .. name
                local on = (t.ru and "Вкл. " or "Included: ") .. name
                for _, label in ipairs({off, on, off}) do
                    t.click(panel, label, "Toggle" .. option[1])
                    game.wait(0.1)
                end
                t.button(panel, on)
            end
            panel.call("UpdateFlags")
            t.click(panel, "Continue", "Continue")
            assert(panel.getVar("NextStep") == "SetupUnits")
            panel.setVar("NextStep", "ExpansionMenu")
            game.wait(0.1)
            assert(panel.getDescription():find("Versus:" .. mode .. ";LoME;WoME;KoME;TFoE;BotF;HftR;", 1, true))
        end)
    end
end
