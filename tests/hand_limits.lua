local zones = { Blue = "63b83a", Red = "822861", Green = "588435", Yellow = "71d77a" }
local modes = {
    { "1v1", { Blue = 6, Red = 6 } },
    { "1v1Compact", { Blue = 6, Red = 6 } },
    { "1v2", { Blue = 6, Red = 4, Yellow = 4 } },
    { "2v2", { Blue = 4, Red = 4, Green = 4, Yellow = 4 } },
}

local function hand(game, color)
    local zone = game.load(zones[color])
    local cards = {}
    function zone.getObjects() return cards end
    local function enter(card)
        table.insert(cards, card)
        game.global.getVar("onObjectEnterZone")(zone, card)
    end
    local function leave()
        game.global.getVar("onObjectLeaveZone")(zone, table.remove(cards))
    end
    local function warning(text)
        if not text then
            assert(#zone.buttons == 0, "Unexpected warning for " .. color)
            return
        end
        for _, entry in ipairs(zone.buttons) do
            if entry.label:find(text, 1, true) then return end
        end
        error("Missing " .. color .. " warning: " .. text)
    end
    return { enter = enter, leave = leave, warning = warning, cards = cards }
end

return function(scenario, t)
    for _, mode in ipairs(modes) do
        scenario("Hand limits " .. mode[1], function(game, save)
            local panel = game.load(t.panelId)
            panel.call("CreatePlayersMenu")
            t.click(panel, t.labels[mode[1]], "Choose" .. mode[1])
            for color, events in pairs(mode[2]) do
                local h = hand(game, color)
                local shadow = color == "Red" or color == "Yellow"
                local function check(deck, kind, limit)
                    local cards = t.find(save.ObjectStates, deck).ContainedObjects
                    for i = 1, limit do h.enter(game.spawn(cards[i])) end
                    h.warning()
                    h.enter(game.spawn(cards[limit + 1]))
                    h.warning(t.ru and ("Сбросьте лишние карты %s (1). В руке %d, лимит %d."):format(
                        kind == "Event" and "событий" or "фракций", limit + 1, limit) or ("Discard 1 %s Card(s) (In Hand: %d, Limit: %d)"):format(kind, limit + 1, limit))
                    h.leave()
                    h.warning()
                end
                check(shadow and "8c377e" or "ba06c3", "Event", events)
                check(shadow and "f8a472" or "6897dc", "Faction", events == 6 and 4 or 3)
            end
        end)
    end

    scenario("Check both limits after the entire draw", function(game, save)
        local panel = t.restore(game, "Panel;Round:2;Turn:2;Phase:0;Step:Phase1;WoME;")
        game.load(t.ringBearers)
        game.physics.cast = function() return {} end
        game.wait(0.1)
        local h = hand(game, "Blue")
        for _, deck in ipairs({"ba06c3", "6897dc"}) do
            local cards = t.find(save.ObjectStates, deck).ContainedObjects
            for i = 1, (deck == "ba06c3" and 7 or 5) do
                h.enter(game.spawn(cards[i]))
                h.warning()
            end
        end
        t.click(panel, "Continue", "Continue")
        game.wait(0.1)
        h.warning(t.ru and "карты событий (1)" or "Discard 1 Event")
        h.warning(t.ru and "карты фракций (1)" or "Discard 1 Faction")
        game.global.call("SetRulesWarnings", { enabled = false })
        h.warning()
        assert(#h.cards == 12)
        game.global.call("SetRulesWarnings", { enabled = true })
        h.warning(t.ru and "карты событий (1)" or "Discard 1 Event")
        h.warning(t.ru and "карты фракций (1)" or "Discard 1 Faction")
    end)
end
