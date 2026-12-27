-- HftR pp. 36–37. The players enter the result of the separate game.
local shadow = {
    {"SPT1", "Shadow Token (Advance political track)", "e121d4"},
    {"SPT2", "Shadow Token (Move Nazgul and minions)", "124e70"},
}
local free = {
    {"FPT1", "Free Peoples Token (Advance political track)", "7b62e4"},
    {"FPT2", "Free Peoples Token (Draw event card)", "e233d5"},
}

return function(scenario, t)
    local function prologue(game, award, compact)
        local names = {
            SPT1 = "Тень — политика", SPT2 = "Тень — назгулы и приспешники",
            FPT1 = "Свободные народы — политика", FPT2 = "Свободные народы — карта события",
        }
        local panel = t.restore(game, "Panel;Round:1;Turn:1;Phase:0;Step:HuntForTheRingMenu;Versus:1v1;HftR;LoME;"
            .. (compact and "Compact;" or ""))
        local tokens = {}
        for _, group in ipairs({shadow, free}) do
            for _, token in ipairs(group) do tokens[token[1]] = game.load(token[3]) end
        end
        game.wait(0.1)
        local function select(group, choices, color)
            for _, index in ipairs(choices) do
                local key, label = group[index][1], group[index][2]
                t.click(panel, t.ru and "Выкл. " .. names[key] or "Excluded: " .. label, "ToggleHftR" .. key, color)
                game.wait(0.1)
                t.button(panel, t.ru and "Вкл. " .. names[key] or "Included: " .. label)
            end
        end
        select(shadow, award.sa, "Red")
        select(free, award.fp, "Blue")
        local summary = t.ru and "Жетоны Тени — %d, Свободных народов — %d" or "Shadow has %d tokens. Free Peoples has %d tokens."
        t.button(panel, summary:format(#award.sa, #award.fp))
        t.click(panel, "Continue", "Continue")
        assert(panel.getVar("NextStep") == "TheFateOfEreborMenu")
        local function check(group, choices, x, z)
            for _, index in ipairs(choices) do
                local token = tokens[group[index][1]]
                local p = token.getPosition()
                assert(p.x == x[index] and p.z == z[index], token.getName())
                assert(game.objects[token.getGUID()] == token)
            end
            for index, token in ipairs(group) do
                if index ~= choices[1] and index ~= choices[2] then
                    assert(not tokens[token[1]].position, "Unselected token was awarded")
                end
            end
        end
        local function verify()
            check(shadow, award.sa, {12.5, 12.5}, {-33, -35})
            if compact then check(free, award.fp, {-13, -13}, {-33, -35})
            else check(free, award.fp, {-17, -19}, {27.5, 27.5}) end
        end
        verify()
        return panel, verify
    end

    local awards = {
        {name = "early corruption", sa = {1,2}, fp = {}},
        {name = "three or more Company cards", sa = {}, fp = {1,2}},
    }
    for i = 1, 2 do
        table.insert(awards, {name = "corruption from step eight " .. i, sa = {i}, fp = {}})
        table.insert(awards, {name = "one or two Company cards " .. i, sa = {}, fp = {i}})
        for j = 1, 2 do
            table.insert(awards, {name = "no Company cards " .. i .. "/" .. j, sa = {i}, fp = {j}})
        end
    end
    for _, award in ipairs(awards) do
        scenario("HftR: " .. award.name, function(game) prologue(game, award, false) end)
    end
    scenario("HftR: compact hand", function(game) prologue(game, awards[2], true) end)

    -- LoME pp. 30–31. Reuse the same table and its prologue tokens.
    for _, case in ipairs({{outside = 0}, {outside = 1, pick = 1}, {outside = 1, pick = 2}, {outside = 2}}) do
        scenario(("Council: %d outside, choice %s"):format(case.outside, case.pick or "-"), function(game, save)
            local panel, verify = prologue(game, awards[1], false)
            local council = {game.load("d8b25b"), game.load("55ee6d")}
            game.load(t.ringBearers)
            game.load("416864").putObject = function(obj) game.objects[obj.getGUID()] = nil end
            local units = t.find(save.ObjectStates, "0e5fd1").ContainedObjects
            local inside = {}
            for i, id in ipairs({"eefb8f", "706850", "9247bd", "5f2dc7", "d421d7"}) do
                if i > case.outside then table.insert(inside, {hit_object = game.spawn(t.find(units, id))}) end
            end
            game.physics.cast = function(params)
                if params.origin[1] == 27.59 or params.origin[1] == 27.6 then return inside end
                return {}
            end
            panel.setVar("NextStep", "Phase2")
            game.wait(0.1)
            t.click(panel, "Continue", "Continue")
            if case.pick then
                game.wait(0.1)
                assert(not council[1].position and not council[2].position)
                local label = case.pick == 1 and "Move Nazgul and Minions (Shadow Token)"
                    or "Advance a Shadow Nation on the\nPolitical Track (Shadow Token)"
                t.click(panel, label, "ChooseShadowToken" .. case.pick, "Red")
            end
            assert(panel.getVar("NextStep") == "Phase3" and panel.getVar("Step") == "")
            for i, token in ipairs(council) do
                if case.outside == 2 or case.pick == i then
                    assert(game.objects[token.getGUID()] == token)
                    assert(token.position[3] == (case.outside == 2 and i == 2 and -31 or -29))
                else
                    assert(not game.objects[token.getGUID()] and not token.position)
                end
            end
            verify()
        end)
    end

    -- WoME pp. 7, 10–11. The stand deals all six. Eligibility is checked by players.
    for color, zoneId in pairs({Blue = "63b83a", Green = "588435", Red = "822861", Yellow = "71d77a"}) do
        scenario("Call to Battle: " .. color, function(game, save)
            local sa = color == "Red" or color == "Yellow"
            local stand = game.load(sa and "9e8059" or "9fca62")
            local deck = game.load(sa and "501b50" or "d9956f")
            local cards = t.find(save.ObjectStates, deck.getGUID()).ContainedObjects
            local ordinary = game.spawn(t.find(save.ObjectStates, sa and "8c377e" or "ba06c3").ContainedObjects[1])
            local dealt = {ordinary}
            local zone = game.objects[zoneId] or game.load(zoneId)
            game.load(t.panelId)
            stand.call("onLoad")
            function zone.getObjects()
                local hand = {}
                for _, card in ipairs(dealt) do
                    if not card.position then table.insert(hand, card) end
                end
                return hand
            end
            stand.getVar("Player")[color].getHandObjects = zone.getObjects
            local deals = 0
            deck.tag = "Deck"
            local caption = deck.getName()
            deck.setName("same")
            function deck.setName(name) assert(name == caption) end
            function deck.getObjects()
                local contents = {}
                for _, card in ipairs(cards) do
                    table.insert(contents, {guid = card.GUID, description = card.Description, name = "same"})
                end
                return contents
            end
            local wrong = {tag = "Deck", getObjects = function() return {{description = ordinary.getDescription()}} end}
            function deck.getQuantity() return #cards end
            function deck.deal(count, recipient)
                assert(recipient == color and count == 6 and #cards == count)
                deals = deals + 1
                for _, card in ipairs(cards) do table.insert(dealt, game.spawn(card)) end
                game.objects[deck.getGUID()] = nil
            end
            local target = stand.getPosition()
            game.physics.cast = function(params)
                assert(params.origin.x == target.x and params.origin.z == target.z)
                if deals == 0 then return {{hit_object = wrong}, {hit_object = deck}} end
                -- TTS forms a new deck only from the cards returned to the stand.
                for _, card in ipairs(cards) do
                    local returned = game.objects[card.GUID]
                    local p = returned.getPosition()
                    if not returned.position or p.x ~= target.x or p.z ~= target.z then return {} end
                    assert(returned.getRotation().z == 180)
                end
                local stack = game.spawn({GUID = "new-stack", Name = "Deck"})
                stack.tag = "Deck"
                stack.setName, stack.getObjects = deck.setName, deck.getObjects
                stack.getQuantity, stack.deal = deck.getQuantity, deck.deal
                return {{hit_object = stack}}
            end
            t.click(stand, t.ru and "Взять в руку" or "Add to Hand", "AddToHand", color)
            game.wait(0.6)
            assert(deals == 1 and #zone.getObjects() == 7 and #game.threads == 0)
            t.click(stand, t.ru and "Вернуть" or "Return Cards", "ReturnCards", color)
            game.wait(0.5)
            local hand = zone.getObjects()
            assert(#hand == 1 and hand[1] == ordinary and not ordinary.rotation)
            assert(#game.threads == 0 and stand.getVar("DeckID") == "new-stack")
            assert(game.objects["new-stack"].getDescription() == deck.getDescription())
            t.click(stand, t.ru and "Взять в руку" or "Add to Hand", "AddToHand", color)
            game.wait(0.6)
            assert(deals == 2 and #zone.getObjects() == 7 and #game.threads == 0 and #game.messages == 0)
        end)
    end

    -- KoME pp. 11–12. The player removes one Eye and clicks once per remaining Eye.
    for _, eyes in ipairs({2, 4}) do
        scenario("Corruption: " .. eyes .. " Eyes", function(game, save)
            local board = game.load("3caf09")
            local pool = game.load("002387")
            local tiles = t.find(save.ObjectStates, "002387").ContainedObjects
            local order = {"9ec4f1", "5ca03d", "71f5b1"} -- ordinary 0, 1, 2
            local drawn, shuffles = {}, 0
            function pool.getQuantity() return #tiles - #drawn end
            function pool.shuffle() shuffles = shuffles + 1 end
            function pool.takeObject(params)
                local tile = game.spawn(t.find(tiles, order[#drawn + 1]))
                tile.setName("secret")
                if params and params.rotation then tile.setRotation(params.rotation) end
                -- The numbered face of the Hunt Tile mesh points up at zero rotation.
                assert(tile.getRotation().z == 180 and params.smooth == false, "Tile exposed on extraction")
                table.insert(drawn, tile)
                return tile
            end
            game.physics.cast = function(params)
                for _, tile in ipairs(drawn) do
                    local p = tile.getPosition()
                    if p.x == params.origin[1] and p.z == params.origin[3] then return {{hit_object = tile}} end
                end
                return {}
            end
            board.call("onLoad")
            for i = 1, eyes - 1 do
                t.click(board, t.ru and "Взять жетон" or "Draw Tile", "DrawTileCorruption", "Red")
                game.wait(0.1)
                assert(shuffles == i and #drawn == i and #game.threads == 0)
                local p = drawn[i].getPosition()
                assert(drawn[i].getGUID() == order[i])
                local messages = table.concat(game.messages)
                assert(not messages:find("secret", 1, true) and not messages:find(order[i], 1, true))
                assert(p.x == -50 + (i - 1) * 2 and p.z == -21 and drawn[i].getRotation().z == 180)
            end
        end)
    end
end
