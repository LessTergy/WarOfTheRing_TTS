return function(scenario, t)
    scenario("Preferences: ignore legacy scale and preserve model settings", function(game)
        local panel = game.load("c35be9")
        local notes = panel.getGMNotes()
        assert(not notes:find("Scale:", 1, true))
        panel.setGMNotes("Scale:110;" .. notes)
        panel.call("onLoad")
        assert(panel.getTable("Settings").FigureScale == nil)
        for _, button in ipairs(panel.buttons) do
            assert(not button.click_function:find("Scale") and not button.label:find("%%"))
        end
        t.button(panel, "Figure Models")
        panel.call("Armies2D")
        panel.call("RecordPreferences")
        assert(not panel.getGMNotes():find("Scale:", 1, true))
        panel.call("onLoad")
        assert(panel.getTable("Settings").ArmiesType == "2D")
    end)
end
