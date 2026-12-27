return function(scenario, t)
    for _, side in ipairs({
        {"Blue", "6897dc", "2d4c4f", "ba06c3", "b18c8a"},
        {"Red", "f8a472", "bbab30", "8c377e", "61c02b"}
    }) do
        scenario("Discard event and faction " .. side[1], function(game, save)
            for i = 2, 4, 2 do
                local spot = game.load(side[i + 1])
                local card = game.spawn(t.find(save.ObjectStates, side[i]).ContainedObjects[1])
                card.setName("same")
                game.global.call("DiscardCard", card)
                assert(card.getPosition().x == spot.getPosition().x and card.getPosition().z == spot.getPosition().z)
                assert(#game.messages == 0)
            end
        end)
    end
end
