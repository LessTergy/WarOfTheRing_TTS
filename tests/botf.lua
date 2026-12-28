-- The Breaking of the Fellowship, pp. 8–9.
local components, removed = "0e5fd1", "416864"
local whiteWizard, saruman = "da86b4", "d2697c"
local progress, corruption = "6b62ef", "abe1b3"
local fpLeader, shadowLeader = "74461e", "a25766"
local fpCharacter, fpStrategy = "ba06c3", "240819"
local shCharacter, shStrategy = "8c377e", "6508fd"

return function(scenario, t)
    local colors = {Blue = "синий", Green = "зелёный", Red = "красный", Yellow = "жёлтый"}
    local leaderNames = {Blue = "Гондор (синий)", Green = "Рохан (зелёный)",
        Red = "Король-чародей (красный)", Yellow = "Саруман (жёлтый)"}
    local function drawMessage(color, kind)
        if t.ru then
            local cards = {Character = "героического события", Strategy = "стратегического события", Faction = "фракции"}
            return "Игрок (" .. colors[color] .. ") берёт 1 карту " .. cards[kind] .. "."
        end
        return color .. " player draws 1 " .. kind .. (kind == "Faction" and " card." or " Event card.")
    end
    local function leaders(game, save)
        local units = t.find(save.ObjectStates, components).ContainedObjects
        local wizard = game.spawn(t.find(units, whiteWizard))
        local minion = game.spawn(t.find(units, saruman))
        wizard.setGMNotes("Region:;")
        minion.setGMNotes("Region:;")
        return wizard, minion
    end

    scenario("BotF setup: revealed at zero, corruption three", function(game, save)
        game.load(t.panelId)
        game.load(t.ringBearers)
        game.load(t.companionBag).getObjects = function() return {} end
        game.load(removed).putObject = function(obj) game.objects[obj.getGUID()] = nil end
        game.physics.cast = function() return {} end
        local wizard, minion = leaders(game, save)
        local templates = t.find(save.ObjectStates, components).ContainedObjects
        local riders = {}
        for i = 1, 5 do
            local model = t.find(templates, i % 2 == 0 and "891798" or "8ffd8c")
            riders[i] = game.spawn(setmetatable({GUID = "abc00" .. i}, {__index = model}))
            riders[i].setName("renamed")
            riders[i].setGMNotes(i == 1 and "Region:Barad~Dur;" or "Region:Nazgul Reinforcements;")
        end
        local companions = {t.gandalf, "02f2cc", "6098c7", "a0deb9", "78f279", "dd1dde", "fcbc2d"}
        for _, id in ipairs(companions) do
            local card = game.load(id)
            card.setDescription(card.getDescription() .. "Fellowship;")
            function card.setHiddenFrom() end
            function card.setLock() end
        end
        local sarumanCard, whiteWizardCard = "8039f2", "0546b6"
        game.load(sarumanCard)
        game.load(whiteWizardCard)
        local marker = game.load(progress)
        local damage = game.load(corruption)
        marker.call("onLoad")
        game.global.call("SetupBreakingOfTheFellowship", {})
        -- Stop at the yield after track setup, before Hunt and event deck changes.
        for _ = 1, 600 do
            if damage.position then break end
            game.tick()
        end
        assert(riders[1].getGMNotes() == "Region:Eastemnet;")
        local expected = {["North Ithilien"] = true, Dagorlad = true, ["North Rhun"] = true,
            ["Nazgul Reinforcements"] = true}
        for i = 2, 5 do
            local region = riders[i].getGMNotes():match("^Region:(.+);$")
            assert(expected[region], riders[i].getGMNotes())
            expected[region] = nil
        end
        assert(wizard.getGMNotes() == "Region:Lorien;" and minion.getGMNotes() == "Region:Orthanc;")
        assert(marker.position and math.floor((marker.getPosition().x - 5) / 1.58) == 0)
        assert(marker.getRotation().y == 180, "Expected Fellowship marker facing 180 degrees")
        assert(damage.position and math.floor((damage.getPosition().x - 5) / 1.58) == 3)
        marker.call("onCollisionEnter", {})
        local message = game.messages[#game.messages]
        assert(message == (t.ru and "Братство раскрыто." or "Fellowship is Revealed."), "Expected revealed, got " .. tostring(message))
    end)

    local function eventDecks(game, save)
        local hands = { Blue = {}, Green = {}, Red = {}, Yellow = {} }
        local function deck(id, side, kind)
            local cards = t.find(save.ObjectStates, id).ContainedObjects
            local index = 0
            game.load(id).deal = function(count, color)
                assert((color == "Blue" or color == "Green") == (side == "FP"), "Wrong side " .. color)
                for _ = 1, count do
                    index = index + 1
                    table.insert(hands[color], { guid = assert(cards[index].GUID), kind = kind })
                end
            end
        end
        deck(fpCharacter, "FP", "C")
        deck(fpStrategy, "FP", "S")
        deck(shCharacter, "SH", "C")
        deck(shStrategy, "SH", "S")
        return hands
    end

    -- Skip setup and phases unrelated to the draw, keeping the same panel and decks.
    local function performDraw(game, panel, mode, turn)
        t.click(panel, "Start Turn " .. turn, "StartTurn")
        if mode ~= "1v1" then
            local leader = game.objects[shadowLeader].getPosition()
            local expectedX = turn % 2 == 1 and 17.5 or -30.5
            assert(leader.x == expectedX and leader.z == -65.6, "Wrong Shadow leader position")
        end
        game.wait(0.1)
        t.click(panel, "Perform Phase 1:\nRecover Action Dice and\nDraw Event Cards.", "PerformPhase1")
        game.wait(2)
        assert(#game.threads == 1, "Dice gathering did not finish")
    end

    local function startDraw(game, panel, mode, turn)
        panel.setVar("NextStep", "StartTurn")
        panel.setVar("Step", "")
        game.wait(0.1)
        performDraw(game, panel, mode, turn)
    end

    local function prepareDraw(game, save, enabled)
        t.loadDice(game, save)
        game.load(t.ringBearers)
        game.load(fpLeader)
        game.load(shadowLeader)
        game.physics.cast = function() return {} end
        if enabled then
            local wizard, minion = leaders(game, save)
            wizard.setPosition({4.45, 1.76, 8})
            minion.setPosition({-1, 1.76, -0.88})
        end
        local hands = eventDecks(game, save)
        local factions = {}
        local function factionDeck(id, side)
            game.load(id).deal = function(count, color)
                assert(count == 1)
                table.insert(factions, side .. color)
            end
        end
        factionDeck("6897dc", "FP")
        factionDeck("f8a472", "SH")
        return hands, factions
    end

    local function phaseOne(game, save, mode, enabled, turn, wome)
        local hands, factions = prepareDraw(game, save, enabled)
        local description = ("Panel;Round:%d;Phase:0;Turn:%d;Step:PlayersMenu;%s"):format(
            turn - 1, turn - 1, enabled and "BotF;" or "")
        local panel = t.restore(game, description .. (wome and "WoME;" or ""))
        game.wait(0.1)
        t.click(panel, t.labels[mode], "Choose" .. mode)
        game.wait(0.1)
        startDraw(game, panel, mode, turn)
        return panel, hands, factions
    end

    local function expectHand(hand, characters, strategies)
        local count = 0
        for _, card in ipairs(hand) do
            if card.kind == "C" then count = count + 1 end
        end
        assert(count == characters and #hand - count == strategies,
            ("Expected %dC/%dS, got %dC/%dS"):format(characters, strategies, count, #hand - count))
    end

    -- Check every offered split. Only the side as a whole needs both types.
    local function choices(panel, total, minC, maxC)
        local offered = {}
        for _, entry in ipairs(panel.buttons) do
            local c, s = entry.click_function:match("^DrawC(%d+)S(%d+)$")
            if c then
                c, s = tonumber(c), tonumber(s)
                assert(c + s == total and c >= minC and c <= maxC and not offered[c], entry.click_function)
                offered[c] = true
            end
        end
        for c = minC, maxC do assert(offered[c], "Missing split with " .. c .. " character cards") end
    end

    local function choose(game, panel, color, c, s)
        local handler = "DrawC" .. c .. "S" .. s
        for _, entry in ipairs(panel.buttons) do
            if entry.click_function == handler then
                t.click(panel, entry.label, handler, color)
                game.wait(0.1)
                return
            end
        end
        error("Missing " .. handler .. " for " .. color)
    end

    local function once(game, expected)
        local count = 0
        for _, step in ipairs(game.steps) do
            if step == expected then count = count + 1 end
        end
        assert(count == 1, "Expected one visit to " .. expected .. ", got " .. count)
    end

    local function phaseTwo(game, panel)
        t.button(panel, "Phase 2) Fellowship Phase")
        assert(game.global.getVar("Phase") == 2)
        once(game, "Phase2")
    end

    scenario("BotF opening dice 5/8", function(game, save)
        local panel = phaseOne(game, save, "1v1", true, 1)
        local ids, spots = game.global.call("GetIDs"), panel.getVar("Spots")
        local function pool(dice, box, expected)
            local count = 0
            for _, id in pairs(dice) do
                for _, spot in ipairs(box) do
                    if game.objects[id].position == spot then count = count + 1 end
                end
            end
            assert(count == expected, "Expected " .. expected .. " dice, got " .. count)
        end
        pool(ids.FreePeoplesActionDice, spots.FreePeoplesDiceBox, 5)
        pool(ids.ShadowActionDice, spots.ShadowDiceBox, 8)
    end)

    scenario("BotF 1v1 opening hands", function(game, save)
        local panel, hands = phaseOne(game, save, "1v1", true, 1)
        choices(panel, 4, 1, 3)
        choose(game, panel, "Blue", 1, 3)
        choices(panel, 6, 1, 5)
        choose(game, panel, "Red", 5, 1)
        expectHand(hands.Blue, 1, 3)
        expectHand(hands.Red, 5, 1)
        expectHand(hands.Green, 0, 0)
        expectHand(hands.Yellow, 0, 0)
        phaseTwo(game, panel)
    end)

    for _, mode in ipairs({"1v2", "2v2"}) do
        scenario("BotF " .. mode .. " Witch-King to Saruman", function(game, save)
            local panel, hands = phaseOne(game, save, mode, true, 1)
            if mode == "2v2" then
                choices(panel, 2, 0, 2)
                choose(game, panel, "Blue", 2, 0)
                choices(panel, 2, 0, 1)
                choose(game, panel, "Green", 0, 2)
            else
                choose(game, panel, "Blue", 2, 2)
            end
            choices(panel, 3, 0, 3)
            choose(game, panel, "Red", 3, 0)
            once(game, "Phase1_BotF_TheWitchKingDrawMenu")
            once(game, "Phase1_BotF_SarumanDrawMenu")
            local title = panel.buttons[1].label
            assert(title:find(t.ru and "Саруман (жёлтый)" or "Saruman (Yellow)", 1, true), "Expected Saruman, got " .. title)
            choices(panel, 3, 0, 2)
            choose(game, panel, "Yellow", 0, 3)
            expectHand(hands.Blue, 2, mode == "2v2" and 0 or 2)
            expectHand(hands.Green, 0, mode == "2v2" and 2 or 0)
            expectHand(hands.Red, 3, 0)
            expectHand(hands.Yellow, 0, 3)
            phaseTwo(game, panel)
        end)
    end

    scenario("BotF Blue waits for Green before receiving cards", function(game, save)
        local panel, hands = phaseOne(game, save, "2v2", true, 1)
        choose(game, panel, "Blue", 0, 2)
        choices(panel, 2, 1, 2)
        assert(#hands.Blue == 0, "Dealt to Blue before Green chose")
    end)

    scenario("BotF Red waits for Yellow before receiving cards", function(game, save)
        local panel, hands = phaseOne(game, save, "1v2", true, 1)
        choose(game, panel, "Blue", 2, 2)
        choose(game, panel, "Red", 0, 3)
        assert(#hands.Red == 0, "Dealt to Red before Yellow chose")
    end)

    scenario("BotF Saruman choices after Red takes strategy only", function(game, save)
        local panel, hands = phaseOne(game, save, "1v2", true, 1)
        choose(game, panel, "Blue", 2, 2)
        choose(game, panel, "Red", 0, 3)
        once(game, "Phase1_BotF_SarumanDrawMenu")
        choices(panel, 3, 1, 3)
        choose(game, panel, "Yellow", 3, 0)
        expectHand(hands.Red, 0, 3)
        expectHand(hands.Yellow, 3, 0)
        phaseTwo(game, panel)
    end)

    local function resumeDraw(save, description)
        local game = t.newTable(save)
        game.load("71d77a").getObjects = function() return {} end
        game.physics.cast = function() return {} end
        game.load(t.ringBearers)
        local hands = eventDecks(game, save)
        local panel = t.restore(game, description)
        game.wait(0.1)
        return game, panel, hands
    end

    scenario("BotF restore both pending choices and ignore duplicate clicks", function(game, save)
        local panel, hands = phaseOne(game, save, "2v2", true, 1)
        choose(game, panel, "Blue", 0, 2)
        game, panel, hands = resumeDraw(save, panel.getDescription())
        choices(panel, 2, 1, 2)
        choose(game, panel, "Green", 2, 0)
        expectHand(hands.Blue, 0, 2)
        expectHand(hands.Green, 2, 0)
        choose(game, panel, "Red", 1, 2)
        game, panel, hands = resumeDraw(save, panel.getDescription())
        choices(panel, 3, 0, 3)
        local handler = panel.getVar("DrawC2S1")
        handler(panel, "Yellow", false)
        handler(panel, "Yellow", false)
        game.wait(0.1)
        expectHand(hands.Red, 1, 2)
        expectHand(hands.Yellow, 2, 1)
        assert(not panel.getDescription():find("BotFCharacters", 1, true))
        phaseTwo(game, panel)
    end)

    scenario("BotF legacy Saruman menu does not redeal Red", function(_, save)
        local game, panel, hands = resumeDraw(save, "Panel;Round:1;Phase:1;Turn:1;Step:Phase1_BotF_SarumanDrawMenu;BotF;")
        choices(panel, 3, 1, 2)
        choose(game, panel, "Yellow", 1, 2)
        expectHand(hands.Red, 0, 0)
        expectHand(hands.Yellow, 1, 2)
        phaseTwo(game, panel)
    end)

    dofile("tests/team_restore.lua")(scenario, t, prepareDraw, performDraw, phaseOne)

    for _, mode in ipairs({"1v1", "1v2", "2v2"}) do
        for _, wome in ipairs({ false, true }) do
            scenario("Three turns " .. mode .. (wome and " WoME" or " base"), function(game, save)
                local panel, hands, factions = phaseOne(game, save, mode, false, 1, wome)
                local firstMessage = 1
                for turn = 1, 3 do
                    if turn > 1 then startDraw(game, panel, mode, turn) end
                    local fp = mode == "2v2" and turn == 2 and "Green" or "Blue"
                    local sh = mode ~= "1v1" and turn == 2 and "Yellow" or "Red"
                    local expectedMessages = {}
                    local function draw(color, paired)
                        if paired and turn > 1 then
                            local kind = turn == 2 and "Strategy" or "Character"
                            t.click(panel, "Draw\n" .. kind .. "\nEvent\nCard", "Draw" .. kind, color)
                            game.wait(0.1)
                            table.insert(expectedMessages, drawMessage(color, kind))
                        else
                            table.insert(expectedMessages, drawMessage(color, "Character"))
                            table.insert(expectedMessages, drawMessage(color, "Strategy"))
                        end
                        if paired then
                            expectHand(hands[color], turn == 3 and 2 or 1, turn == 1 and 1 or 2)
                        else
                            expectHand(hands[color], turn, turn)
                        end
                    end
                    draw("Blue", mode == "2v2")
                    if mode == "2v2" then draw("Green", true) end
                    draw("Red", mode ~= "1v1")
                    if mode ~= "1v1" then draw("Yellow", true) end
                    assert(game.global.getVar("Phase") == 2)
                    local messages = table.concat(game.messages, "\n", firstMessage)
                    firstMessage = #game.messages + 1
                    local function announced(text)
                        assert(messages:find(text, 1, true), "Missing message: " .. text)
                    end
                    for _, text in ipairs(expectedMessages) do announced(text) end
                    if mode == "2v2" then
                        local marker = game.objects[fpLeader].getPosition()
                        assert(marker.x == (turn == 2 and 31.5 or -18) and marker.z == 65.6, "Wrong FP leader")
                        announced(t.ru and "Лидер стороны Свободных народов — " .. leaderNames[fp] or "(" .. fp .. ") has the Free Peoples Leading Player Token.")
                    end
                    if mode ~= "1v1" then announced(t.ru and "Лидер стороны Тьмы — " .. leaderNames[sh] or "(" .. sh .. ") has the Shadow Leading Player Token.") end
                    assert(#factions == (wome and turn * 2 or 0))
                    if wome then
                        assert(factions[turn * 2 - 1] == "FP" .. fp and factions[turn * 2] == "SH" .. sh)
                        announced(drawMessage(fp, "Faction"))
                        announced(drawMessage(sh, "Faction"))
                    end
                end
            end)
        end
        scenario("BotF WoME opening factions " .. mode, function(game, save)
            local _, _, factions = phaseOne(game, save, mode, true, 1, true)
            assert(table.concat(factions, ",") == "FPBlue,SHRed", "Missing opening factions")
        end)
        scenario("Base opening draw " .. mode, function(game, save)
            local panel, hands = phaseOne(game, save, mode, false, 1)
            expectHand(hands.Blue, 1, 1)
            expectHand(hands.Red, 1, 1)
            if mode == "2v2" then expectHand(hands.Green, 1, 1) end
            if mode ~= "1v1" then expectHand(hands.Yellow, 1, 1) end
            phaseTwo(game, panel)
        end)
        scenario("BotF ordinary second draw " .. mode, function(game, save)
            local panel, hands = phaseOne(game, save, mode, true, 2)
            local function draw(color)
                t.click(panel, "Draw\nCharacter\nEvent\nCard", "DrawCharacter", color)
                game.wait(0.1)
                expectHand(hands[color], 1, 0)
            end
            if mode == "2v2" then
                draw("Blue")
                draw("Green")
            else
                expectHand(hands.Blue, 1, 1)
            end
            if mode == "1v1" then
                expectHand(hands.Red, 1, 1)
            else
                draw("Red")
                draw("Yellow")
            end
            phaseTwo(game, panel)
        end)
    end
end
