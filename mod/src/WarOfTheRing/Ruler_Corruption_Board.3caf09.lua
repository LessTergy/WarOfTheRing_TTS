BrandID = "3d983d"
DainID = "554922"
DenethorID = "79b781"
TheodenID = "51d8e0"
ThranduilID = "b6ec8b"
HuntPoolID = "002387"

BrandStatus = ""
DainStatus = ""
DenethorStatus = ""
TheodenStatus = ""
ThranduilStatus = ""

function onLoad(save_state)
    RefreshPanel()
end

local function setRulerState(obj, state, caption)
    local description = obj.getDescription():gsub("RulerState:%w+;", "")
    obj.setDescription(description .. "RulerState:" .. state .. ";")
    obj.setName(caption)
end

function RefreshPanel()
    self.clearButtons()

    local IDs = Global.call("GetIDs")
    if IDs == nil then
        return
    end

    BrandID = IDs.Companions.Brand
    DainID = IDs.Companions.Dain
    DenethorID = IDs.Companions.Denethor
    TheodenID = IDs.Companions.Theoden
    ThranduilID = IDs.Companions.Thranduil
    HuntPoolID = IDs.HuntTileBag

    if getObjectFromGUID(BrandID) ~= nil then
        if getObjectFromGUID(BrandID).getDescription():find("RulerState:Awakened;", 1, true) then
            self.createButton({ click_function = "RefreshPanel", function_owner = self, label = --[[ui:rulers.awakened]]"Awakened", position = { -0.15, 0.2, -0.69 }, scale = { 0.2, 0.2, 0.2 }, width = 0, height = 0, font_size = 150, font_color = { 1, 1, 1 } })
        elseif getObjectFromGUID(BrandID).getDescription():find("RulerState:Corrupted;", 1, true) then
            self.createButton({ click_function = "RefreshPanel", function_owner = self, label = --[[ui:rulers.corrupted]]"Corrupted", position = { -0.15, 0.2, -0.53 }, scale = { 0.2, 0.2, 0.2 }, width = 0, height = 0, font_size = 150, font_color = { 0, 0, 0 } })
        end
    end
    if getObjectFromGUID(DainID) ~= nil then
        if getObjectFromGUID(DainID).getDescription():find("RulerState:Awakened;", 1, true) then
            self.createButton({ click_function = "RefreshPanel", function_owner = self, label = --[[ui:rulers.awakened]]"Awakened", position = { -0.15, 0.2, -0.37 }, scale = { 0.2, 0.2, 0.2 }, width = 0, height = 0, font_size = 150, font_color = { 1, 1, 1 } })
        elseif getObjectFromGUID(DainID).getDescription():find("RulerState:Corrupted;", 1, true) then
            self.createButton({ click_function = "RefreshPanel", function_owner = self, label = --[[ui:rulers.corrupted]]"Corrupted", position = { -0.15, 0.2, -0.19 }, scale = { 0.2, 0.2, 0.2 }, width = 0, height = 0, font_size = 150, font_color = { 0, 0, 0 } })
        end
    end
    if getObjectFromGUID(DenethorID) ~= nil then
        if getObjectFromGUID(DenethorID).getDescription():find("RulerState:Awakened;", 1, true) then
            self.createButton({ click_function = "RefreshPanel", function_owner = self, label = --[[ui:rulers.awakened]]"Awakened", position = { -0.15, 0.2, -0.02 }, scale = { 0.2, 0.2, 0.2 }, width = 0, height = 0, font_size = 150, font_color = { 1, 1, 1 } })
        elseif getObjectFromGUID(DenethorID).getDescription():find("RulerState:Corrupted;", 1, true) then
            self.createButton({ click_function = "RefreshPanel", function_owner = self, label = --[[ui:rulers.corrupted]]"Corrupted", position = { -0.15, 0.2, 0.13 }, scale = { 0.2, 0.2, 0.2 }, width = 0, height = 0, font_size = 150, font_color = { 0, 0, 0 } })
        end
    end
    if getObjectFromGUID(TheodenID) ~= nil then
        if getObjectFromGUID(TheodenID).getDescription():find("RulerState:Awakened;", 1, true) then
            self.createButton({ click_function = "RefreshPanel", function_owner = self, label = --[[ui:rulers.awakened]]"Awakened", position = { -0.15, 0.2, 0.32 }, scale = { 0.2, 0.2, 0.2 }, width = 0, height = 0, font_size = 150, font_color = { 1, 1, 1 } })
        elseif getObjectFromGUID(TheodenID).getDescription():find("RulerState:Corrupted;", 1, true) then
            self.createButton({ click_function = "RefreshPanel", function_owner = self, label = --[[ui:rulers.corrupted]]"Corrupted", position = { -0.15, 0.2, 0.47 }, scale = { 0.2, 0.2, 0.2 }, width = 0, height = 0, font_size = 150, font_color = { 0, 0, 0 } })
        end
    end
    if getObjectFromGUID(ThranduilID) ~= nil then
        if getObjectFromGUID(ThranduilID).getDescription():find("RulerState:Awakened;", 1, true) then
            self.createButton({ click_function = "RefreshPanel", function_owner = self, label = --[[ui:rulers.awakened]]"Awakened", position = { -0.15, 0.2, 0.65 }, scale = { 0.2, 0.2, 0.2 }, width = 0, height = 0, font_size = 150, font_color = { 1, 1, 1 } })
        elseif getObjectFromGUID(ThranduilID).getDescription():find("RulerState:Corrupted;", 1, true) then
            self.createButton({ click_function = "RefreshPanel", function_owner = self, label = --[[ui:rulers.corrupted]]"Corrupted", position = { -0.15, 0.2, 0.82 }, scale = { 0.2, 0.2, 0.2 }, width = 0, height = 0, font_size = 150, font_color = { 0, 0, 0 } })
        end
    end
    self.createButton({
        click_function = "GrayBrand",
        function_owner = self,
        label = "",
        position = { -0.45, 0.2, -0.48 },
        scale = { 0.1, 0.1, 0.1 },
        width = 400,
        height = 400,
        font_size = 100,
        color = { 0.5, 0.5, 0.5 },
        tooltip =
        --[[ui:misc.neutral]]"This Ruler is neither Awake nor Corrupt."
    })
    self.createButton({
        click_function = "GrayDain",
        function_owner = self,
        label = "",
        position = { -0.45, 0.2, -0.15 },
        scale = { 0.1, 0.1, 0.1 },
        width = 400,
        height = 400,
        font_size = 100,
        color = { 0.5, 0.5, 0.5 },
        tooltip =
        --[[ui:misc.neutral]]"This Ruler is neither Awake nor Corrupt."
    })
    self.createButton({
        click_function = "GrayDenethor",
        function_owner = self,
        label = "",
        position = { -0.45, 0.2, 0.2 },
        scale = { 0.1, 0.1, 0.1 },
        width = 400,
        height = 400,
        font_size = 100,
        color = { 0.5, 0.5, 0.5 },
        tooltip =
        --[[ui:misc.neutral]]"This Ruler is neither Awake nor Corrupt."
    })
    self.createButton({
        click_function = "GrayTheoden",
        function_owner = self,
        label = "",
        position = { -0.45, 0.2, 0.53 },
        scale = { 0.1, 0.1, 0.1 },
        width = 400,
        height = 400,
        font_size = 100,
        color = { 0.5, 0.5, 0.5 },
        tooltip =
        --[[ui:misc.neutral]]"This Ruler is neither Awake nor Corrupt."
    })
    self.createButton({
        click_function = "GrayThranduil",
        function_owner = self,
        label = "",
        position = { -0.45, 0.2, 0.87 },
        scale = { 0.1, 0.1, 0.1 },
        width = 400,
        height = 400,
        font_size = 100,
        color = { 0.5, 0.5, 0.5 },
        tooltip =
        --[[ui:misc.neutral]]"This Ruler is neither Awake nor Corrupt."
    })
    self.createButton({
        click_function = "WhiteBrand",
        function_owner = self,
        label = "",
        position = { -0.55, 0.2, -0.48 },
        scale = { 0.1, 0.1, 0.1 },
        width = 400,
        height = 400,
        font_size = 100,
        color = { 1, 1, 1 },
        tooltip =
        --[[ui:misc.wake]]"Awaken this Ruler."
    })
    self.createButton({
        click_function = "WhiteDain",
        function_owner = self,
        label = "",
        position = { -0.55, 0.2, -0.15 },
        scale = { 0.1, 0.1, 0.1 },
        width = 400,
        height = 400,
        font_size = 100,
        color = { 1, 1, 1 },
        tooltip =
        --[[ui:misc.wake]]"Awaken this Ruler."
    })
    self.createButton({
        click_function = "WhiteDenethor",
        function_owner = self,
        label = "",
        position = { -0.55, 0.2, 0.2 },
        scale = { 0.1, 0.1, 0.1 },
        width = 400,
        height = 400,
        font_size = 100,
        color = { 1, 1, 1 },
        tooltip =
        --[[ui:misc.wake]]"Awaken this Ruler."
    })
    self.createButton({
        click_function = "WhiteTheoden",
        function_owner = self,
        label = "",
        position = { -0.55, 0.2, 0.53 },
        scale = { 0.1, 0.1, 0.1 },
        width = 400,
        height = 400,
        font_size = 100,
        color = { 1, 1, 1 },
        tooltip =
        --[[ui:misc.wake]]"Awaken this Ruler."
    })
    self.createButton({
        click_function = "WhiteThranduil",
        function_owner = self,
        label = "",
        position = { -0.55, 0.2, 0.87 },
        scale = { 0.1, 0.1, 0.1 },
        width = 400,
        height = 400,
        font_size = 100,
        color = { 1, 1, 1 },
        tooltip =
        --[[ui:misc.wake]]"Awaken this Ruler."
    })
    self.createButton({
        click_function = "BlackBrand",
        function_owner = self,
        label = "",
        position = { -0.35, 0.2, -0.48 },
        scale = { 0.1, 0.1, 0.1 },
        width = 400,
        height = 400,
        font_size = 100,
        color = { 0, 0, 0 },
        tooltip =
        --[[ui:misc.darken]]"Corrupt this Ruler."
    })
    self.createButton({
        click_function = "BlackDain",
        function_owner = self,
        label = "",
        position = { -0.35, 0.2, -0.15 },
        scale = { 0.1, 0.1, 0.1 },
        width = 400,
        height = 400,
        font_size = 100,
        color = { 0, 0, 0 },
        tooltip =
        --[[ui:misc.darken]]"Corrupt this Ruler."
    })
    self.createButton({
        click_function = "BlackDenethor",
        function_owner = self,
        label = "",
        position = { -0.35, 0.2, 0.2 },
        scale = { 0.1, 0.1, 0.1 },
        width = 400,
        height = 400,
        font_size = 100,
        color = { 0, 0, 0 },
        tooltip =
        --[[ui:misc.darken]]"Corrupt this Ruler."
    })
    self.createButton({
        click_function = "BlackTheoden",
        function_owner = self,
        label = "",
        position = { -0.35, 0.2, 0.53 },
        scale = { 0.1, 0.1, 0.1 },
        width = 400,
        height = 400,
        font_size = 100,
        color = { 0, 0, 0 },
        tooltip =
        --[[ui:misc.darken]]"Corrupt this Ruler."
    })
    self.createButton({
        click_function = "BlackThranduil",
        function_owner = self,
        label = "",
        position = { -0.35, 0.2, 0.87 },
        scale = { 0.1, 0.1, 0.1 },
        width = 400,
        height = 400,
        font_size = 100,
        color = { 0, 0, 0 },
        tooltip =
        --[[ui:misc.darken]]"Corrupt this Ruler."
    })
    --draw tile button
    self.createButton({
        click_function = "DrawTileCorruption",
        function_owner = self,
        label = --[[ui:hunt.draw]]"Draw Tile",
        position = { -0.48, 0, 1.08 },
        scale = { 0.2, 0.2, 0.2 },
        width = 1000,
        height = 300,
        font_size = 150,
        color = { 0, 0, 0 },
        font_color = { 1, 1, 0 },
        tooltip =
        --[[ui:hunt.corrupt]]"Draw a Tile face down and attempt to to corrupt a Sovereign."
    })
end

function DrawTileCorruption(Object, PlayerColor)
    function DrawTileCorruptionCoroutine()
        local HuntPool = getObjectFromGUID(HuntPoolID)
        if HuntPool ~= nil then
            if HuntPool.getQuantity() < 1 then
                printToAll(--[[ui:hunt.empty]]"Hunt Pool is empty.")
            else
                --shuffle the hunt pool
                printToAll(--[[text:hunt.mixHidden]]"\nShuffling " .. HuntPool.getQuantity() .. " Tiles in the Hunt Pool"--[[/text]])
                HuntPool.shuffle()
                coroutine.yield(0)
                printToAll(--[[ui:hunt.hidden]]"Drawing a face down Hunt Tile from the Hunt Pool")

                local tiles = Global.call("GetIDs").HuntTiles
                local NextSpot = { -50, 1.03, -21 }
                for X = 1, 3 do
                    local Free = true --spot is free?
                    for _, Obj in pairs(Physics.cast({ origin = { NextSpot[1] + (X - 1) * 2, NextSpot[2], NextSpot[3] }, direction = { 0, 1, 0 }, type = 3, size = { 1, 1, 1 }, orientation = { 0, 0, 0 }, max_distance = 0, debug = false })) do
                        if tiles[Obj.hit_object.getGUID()] then
                            Free = false
                            break
                        end
                    end
                    if Free then
                        NextSpot = { NextSpot[1] + (X - 1) * 2, NextSpot[2], NextSpot[3] }
                        break
                    end
                end

                -- Start face down so the move never rotates through the numbered face.
                local HuntTile = HuntPool.takeObject({ rotation = { 0, 180, 180 }, smooth = false })
                HuntTile.setPositionSmooth({ NextSpot[1], NextSpot[2] + 0.5, NextSpot[3] }, false, true)
                coroutine.yield(0)
            end
        else
            print("Uhoh! Could not find the Hunt Pool (ID:", HuntPoolID, ")")
        end
        return 1
    end

    startLuaCoroutine(self, "DrawTileCorruptionCoroutine")
end

function GrayBrand()
    local IDs = Global.call("GetIDs")
    BrandID = IDs.Companions.Brand
    if getObjectFromGUID(BrandID) ~= nil then
        setRulerState(getObjectFromGUID(BrandID), "Normal", --[[ui:rulers.Brand]]"Brand: King of Dale")
        if string.find(getObjectFromGUID(BrandID).getDescription(), "Marble;") ~= nil then
            getObjectFromGUID(BrandID).setColorTint({ 0.75, 0.75, 0.75 })
        else
            getObjectFromGUID(BrandID).setColorTint({ 0.5, 0.5, 0.5 })
        end
        RefreshPanel()
    end
end

function GrayDain()
    local IDs = Global.call("GetIDs")
    DainID = IDs.Companions.Dain
    if getObjectFromGUID(DainID) ~= nil then
        setRulerState(getObjectFromGUID(DainID), "Normal", --[[ui:rulers.Dain]]"Dain: King Under the Mountain")
        if string.find(getObjectFromGUID(DainID).getDescription(), "Marble;") ~= nil then
            getObjectFromGUID(DainID).setColorTint({ 0.75, 0.75, 0.75 })
        else
            getObjectFromGUID(DainID).setColorTint({ 0.5, 0.5, 0.5 })
        end
        RefreshPanel()
    end
end

function GrayDenethor()
    local IDs = Global.call("GetIDs")
    DenethorID = IDs.Companions.Denethor
    if getObjectFromGUID(DenethorID) ~= nil then
        setRulerState(getObjectFromGUID(DenethorID), "Normal", --[[ui:rulers.Denethor]]"Denethor: Lord Steward of Gondor")
        if string.find(getObjectFromGUID(DenethorID).getDescription(), "Marble;") ~= nil then
            getObjectFromGUID(DenethorID).setColorTint({ 0.75, 0.75, 0.75 })
        else
            getObjectFromGUID(DenethorID).setColorTint({ 0.5, 0.5, 0.5 })
        end
        RefreshPanel()
    end
end

function GrayTheoden()
    local IDs = Global.call("GetIDs")
    TheodenID = IDs.Companions.Theoden
    if getObjectFromGUID(TheodenID) ~= nil then
        setRulerState(getObjectFromGUID(TheodenID), "Normal", --[[ui:rulers.Theoden]]"Theoden: King of the Riddermark")
        if string.find(getObjectFromGUID(TheodenID).getDescription(), "Marble;") ~= nil then
            getObjectFromGUID(TheodenID).setColorTint({ 0.75, 0.75, 0.75 })
        else
            getObjectFromGUID(TheodenID).setColorTint({ 0.5, 0.5, 0.5 })
        end
        RefreshPanel()
    end
end

function GrayThranduil()
    local IDs = Global.call("GetIDs")
    ThranduilID = IDs.Companions.Thranduil
    if getObjectFromGUID(ThranduilID) ~= nil then
        setRulerState(getObjectFromGUID(ThranduilID), "Normal", --[[ui:rulers.Thranduil]]"Thranduil: King of the Woodland Realm")
        if string.find(getObjectFromGUID(ThranduilID).getDescription(), "Marble;") ~= nil then
            getObjectFromGUID(ThranduilID).setColorTint({ 0.75, 0.75, 0.75 })
        else
            getObjectFromGUID(ThranduilID).setColorTint({ 0.5, 0.5, 0.5 })
        end
        RefreshPanel()
    end
end

function WhiteBrand()
    local IDs = Global.call("GetIDs")
    BrandID = IDs.Companions.Brand
    if getObjectFromGUID(BrandID) ~= nil then
        setRulerState(getObjectFromGUID(BrandID), "Awakened", --[[ui:rulers.BrandWhite]]"Brand: King of Dale (Awakened)")
        getObjectFromGUID(BrandID).setColorTint({ 1, 1, 1 })
        Global.call("PlaySound", { ID = 42 })
        RefreshPanel()
    end
end

function WhiteDain()
    local IDs = Global.call("GetIDs")
    DainID = IDs.Companions.Dain
    if getObjectFromGUID(DainID) ~= nil then
        setRulerState(getObjectFromGUID(DainID), "Awakened", --[[ui:rulers.DainWhite]]"Dain: King Under the Mountain (Awakened)")
        getObjectFromGUID(DainID).setColorTint({ 1, 1, 1 })
        Global.call("PlaySound", { ID = 44 })
        RefreshPanel()
    end
end

function WhiteDenethor()
    local IDs = Global.call("GetIDs")
    DenethorID = IDs.Companions.Denethor
    if getObjectFromGUID(DenethorID) ~= nil then
        setRulerState(getObjectFromGUID(DenethorID), "Awakened", --[[ui:rulers.DenethorWhite]]"Denethor: Lord Steward of Gondor (Awakened)")
        getObjectFromGUID(DenethorID).setColorTint({ 1, 1, 1 })
        Global.call("PlaySound", { ID = 46 })
        RefreshPanel()
    end
end

function WhiteTheoden()
    local IDs = Global.call("GetIDs")
    TheodenID = IDs.Companions.Theoden
    if getObjectFromGUID(TheodenID) ~= nil then
        setRulerState(getObjectFromGUID(TheodenID), "Awakened", --[[ui:rulers.TheodenWhite]]"Theoden: King of the Riddermark (Awakened)")
        getObjectFromGUID(TheodenID).setColorTint({ 1, 1, 1 })
        Global.call("PlaySound", { ID = 48 })
        RefreshPanel()
    end
end

function WhiteThranduil()
    local IDs = Global.call("GetIDs")
    ThranduilID = IDs.Companions.Thranduil
    if getObjectFromGUID(ThranduilID) ~= nil then
        setRulerState(getObjectFromGUID(ThranduilID), "Awakened", --[[ui:rulers.ThranduilWhite]]"Thranduil: King of the Woodland Realm (Awakened)")
        getObjectFromGUID(ThranduilID).setColorTint({ 1, 1, 1 })
        Global.call("PlaySound", { ID = 50 })
        RefreshPanel()
    end
end

function BlackBrand()
    local IDs = Global.call("GetIDs")
    BrandID = IDs.Companions.Brand
    if getObjectFromGUID(BrandID) ~= nil then
        setRulerState(getObjectFromGUID(BrandID), "Corrupted", --[[ui:rulers.BrandBlack]]"Brand: Corrupted Ruler")
        if string.find(getObjectFromGUID(BrandID).getDescription(), "Marble;") ~= nil then
            getObjectFromGUID(BrandID).setColorTint({ 0.25, 0.25, 0.25 })
        else
            getObjectFromGUID(BrandID).setColorTint({ 0, 0, 0 })
        end
        Global.call("PlaySound", { ID = 43 })
        RefreshPanel()
    end
end

function BlackDain()
    local IDs = Global.call("GetIDs")
    DainID = IDs.Companions.Dain
    if getObjectFromGUID(DainID) ~= nil then
        setRulerState(getObjectFromGUID(DainID), "Corrupted", --[[ui:rulers.DainBlack]]"Dain: Corrupted Ruler")
        if string.find(getObjectFromGUID(DainID).getDescription(), "Marble;") ~= nil then
            getObjectFromGUID(DainID).setColorTint({ 0.25, 0.25, 0.25 })
        else
            getObjectFromGUID(DainID).setColorTint({ 0, 0, 0 })
        end
        Global.call("PlaySound", { ID = 45 })
        RefreshPanel()
    end
end

function BlackDenethor()
    local IDs = Global.call("GetIDs")
    DenethorID = IDs.Companions.Denethor
    if getObjectFromGUID(DenethorID) ~= nil then
        setRulerState(getObjectFromGUID(DenethorID), "Corrupted", --[[ui:rulers.DenethorBlack]]"Denethor: Corrupted Ruler")
        if string.find(getObjectFromGUID(DenethorID).getDescription(), "Marble;") ~= nil then
            getObjectFromGUID(DenethorID).setColorTint({ 0.25, 0.25, 0.25 })
        else
            getObjectFromGUID(DenethorID).setColorTint({ 0, 0, 0 })
        end
        Global.call("PlaySound", { ID = 47 })
        RefreshPanel()
    end
end

function BlackTheoden()
    local IDs = Global.call("GetIDs")
    TheodenID = IDs.Companions.Theoden
    if getObjectFromGUID(TheodenID) ~= nil then
        setRulerState(getObjectFromGUID(TheodenID), "Corrupted", --[[ui:rulers.TheodenBlack]]"Theoden: Corrupted Ruler")
        if string.find(getObjectFromGUID(TheodenID).getDescription(), "Marble;") ~= nil then
            getObjectFromGUID(TheodenID).setColorTint({ 0.25, 0.25, 0.25 })
        else
            getObjectFromGUID(TheodenID).setColorTint({ 0, 0, 0 })
        end
        Global.call("PlaySound", { ID = 49 })
        RefreshPanel()
    end
end

function BlackThranduil()
    local IDs = Global.call("GetIDs")
    ThranduilID = IDs.Companions.Thranduil
    if getObjectFromGUID(ThranduilID) ~= nil then
        setRulerState(getObjectFromGUID(ThranduilID), "Corrupted", --[[ui:rulers.ThranduilBlack]]"Thranduil: Corrupted Ruler")
        if string.find(getObjectFromGUID(ThranduilID).getDescription(), "Marble;") ~= nil then
            getObjectFromGUID(ThranduilID).setColorTint({ 0.25, 0.25, 0.25 })
        else
            getObjectFromGUID(ThranduilID).setColorTint({ 0, 0, 0 })
        end
        Global.call("PlaySound", { ID = 51 })
        RefreshPanel()
    end
end
