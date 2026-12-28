Settings = {
    CharactersType = "3D",
    NazgulType = "3D",
    ArmiesType = "3D",
    FactionsType = "3D",
    MountDoomType = "3D",
    SettlementsType = "3D",
    DiceType = "Original"
}
require('!/UnitRole')
-- luacheck: read globals unitRole matchesModel
local SettingsCache = {}

local ArmiesSearchConfig = {
    ExcludingRole = "Nazgul",
    Patterns = { "Regular;", "Elite;", "Leader;" },
    PositionOffset = 0
}

local CharactersSearchConfig = {
    ExcludingRole = "Nazgul",
    Patterns = { "Character;", "Minion;" },
    PositionOffset = 1
}

local FactionsSearchConfig = {
    ExcludingRole = "Nazgul",
    Patterns = { "Faction;" },
    PositionOffset = 2
}

local NazgulSearchConfig = {
    IncludingRole = "Nazgul",
    Patterns = { "Leader;" },
    PositionOffset = 3
}

local SettlementsConfigs = {
    Stronghold = { PositionY_3D = 1.16, PositionY_Flat = 0.78, Size = { 1.8, 1, 1.8 } },
    City = { PositionY_3D = 1.09, PositionY_Flat = 0.85, Size = { 1.8, 1, 1.1 } },
    Fortification = { PositionY_3D = 1.01, PositionY_Flat = 0.93, Size = { 1.8, 1, 1.1 } }
}

local GraveBagId = "416864"

function onLoad(save_state)
    InitPreferences()
end

function InitPreferences()
    Settings.CharactersType = Global.call("ReadTag", { Text = self.getGMNotes(), Var = "Characters", Default = "3D" })
    Settings.NazgulType = Global.call("ReadTag", { Text = self.getGMNotes(), Var = "Nazgul", Default = "3D" })
    Settings.ArmiesType = Global.call("ReadTag", { Text = self.getGMNotes(), Var = "Armies", Default = "3D" })
    Settings.FactionsType = Global.call("ReadTag", { Text = self.getGMNotes(), Var = "Factions", Default = "3D" })
    Settings.MountDoomType = Global.call("ReadTag", { Text = self.getGMNotes(), Var = "MtDoom", Default = "3D" })
    Settings.SettlementsType = Global.call("ReadTag", { Text = self.getGMNotes(), Var = "Settlements", Default = "3D" })
    Settings.DiceType = Global.call("ReadTag", { Text = self.getGMNotes(), Var = "Dice", Default = "Original" })

    UpdateSettingsCache()

    ModelLockSetting = Global.call("ReadTag", { Text = self.getGMNotes(), Var = "ModelLock", Default = "0" }) == "1"
    Global.call("RestoreMute")

    ScreamSettingType = Global.call("ReadTag", { Text = self.getGMNotes(), Var = "Scream", Default = "Once" })
    Scream = ScreamSettingType -- Movement and the Hunt Pool read only the applied setting.
    WarningsSettingType = Global.call("ReadTag", { Text = self.getGMNotes(), Var = "Warnings", Default = "On" })
    --On,Off
    Global.setVar("RulesWarnings", WarningsSettingType == "On")
    ApplySettingsFlag = false
    SyncSound()
end

function SyncSound()
    Sound = Global.getVar("Mute") and "Off" or "On"
    local notes = Global.call("UpdateTag", { Text = self.getGMNotes(), Tag = "Sound", Value = Sound })
    if notes ~= self.getGMNotes() then self.setGMNotes(notes) end
    UpdatePanel()
end

function UpdateSettingsCache()
    SettingsCache = DeepCopyTable(Settings)
end

function DeepCopyTable(orig)
    local orig_type = type(orig)
    local copy
    if orig_type == 'table' then
        copy = {}
        for orig_key, orig_value in next, orig, nil do
            copy[DeepCopyTable(orig_key)] = DeepCopyTable(orig_value)
        end
        setmetatable(copy, DeepCopyTable(getmetatable(orig)))
    else -- number, string, boolean, etc
        copy = orig
    end
    return copy
end

-- Layout in thousandths of the square token, measured from the top left.
-- Calibrated against the frame and four separators in the TTS screenshot.
local panelSize = 3.74
local uiScale = { 0.5, 0.5, 0.5 }
local colors = {
    heading = { 227/255, 194/255, 141/255 },
    text = { 243/255, 238/255, 225/255 },
    button = { 53/255, 93/255, 81/255 },
    selected = { 229/255, 185/255, 126/255 },
    dark = { 35/255, 45/255, 38/255 },
    muted = { 0.15, 0.27, 0.24 },
}

local function panelPosition(x, y)
    return { (x - 500) * panelSize / 1000, 0.1, (y - 500) * panelSize / 1000 }
end

function Nothing() end

local function caption(label, x, y, size, color)
    self.createButton({
        click_function = "Nothing", function_owner = self,
        label = label, position = panelPosition(x, y), scale = uiScale,
        width = 0, height = 0, font_size = size, font_color = color,
    })
end

local function drawButtons(y, buttons, value, muted)
    local left, right, gap = 359, 936, 14
    local width = (right - left + gap) / #buttons - gap
    for i, button in ipairs(buttons) do
        local x = left + width / 2 + (i - 1) * (width + gap)
        local selected = not muted and button.value ~= nil and button.value == value
        button.value = nil
        button.position = panelPosition(x, y)
        button.scale = uiScale
        -- At scale 0.5 the visible button extends about 4% beyond its nominal width.
        button.width = math.floor(width * panelSize * 0.96)
        button.height = 184
        button.font_size = 85
        button.color = muted and colors.muted or (selected and colors.selected or colors.button)
        button.font_color = selected and colors.dark or colors.text
        self.createButton(button)
    end
end

local function drawRow(label, y, value, options, muted)
    caption(label, 208, y, 92, colors.text)
    drawButtons(y, options, value, muted)
end

function UpdatePanel()
    self.clearButtons()
    -- Leave room for the leaf on the left of the title.
    caption(--[[ui:preferences.title]]"Preferences", 535, 78, 132, colors.heading)
    drawRow(--[[ui:preferences.armies]]"Armies", 173, Settings.ArmiesType, {
        { value = "3D", label = "3D", click_function = "Armies3D", function_owner = self,
          tooltip = --[[ui:preferences.armyModels]]"Use 3D Models for Armies." },
        { value = "2D", label = "2D", click_function = "Armies2D", function_owner = self,
          tooltip = --[[ui:preferences.armyStands]]"Use 2D Stand-Up Models for Armies." },
        { value = "Marble", label = --[[ui:preferences.round]]"Round", click_function = "ArmiesRound", function_owner = self,
          tooltip = --[[ui:preferences.armyRound]]"Use Round Marble Models for Armies." },
    })
    drawRow(--[[ui:preferences.characters]]"Characters", 239, Settings.CharactersType, {
        { value = "3D", label = "3D", click_function = "Characters3D", function_owner = self,
          tooltip = --[[ui:preferences.heroModels]]"Use 3D Models for Characters." },
        { value = "2D", label = "2D", click_function = "Characters2D", function_owner = self,
          tooltip = --[[ui:preferences.heroStands]]"Use 2D Stand-Up Models for Characters." },
        { value = "Square", label = --[[ui:preferences.square]]"Square", click_function = "CharactersSquare", function_owner = self,
          tooltip = --[[ui:preferences.heroSquare]]"Use Square Marble Models for Characters." },
    })
    drawRow(--[[ui:preferences.factions]]"Factions", 305, Settings.FactionsType, {
        { value = "3D", label = "3D", click_function = "Factions3D", function_owner = self,
          tooltip = --[[ui:preferences.factionModels]]"Use 3D Models for Factions (Warriors of Middle-Earth)." },
        { value = "2D", label = "2D", click_function = "Factions2D", function_owner = self,
          tooltip = --[[ui:preferences.factionStands]]"Use 2D Stand-Up Models for Factions (Warriors of Middle-Earth)." },
        { value = "Marble", label = --[[ui:preferences.round]]"Round", click_function = "FactionsRound", function_owner = self,
          tooltip = --[[ui:preferences.factionRound]]"Use Round Marble Models for Factions (Warriors of Middle-Earth)." },
    })
    drawRow(--[[ui:preferences.nazgul]]"Nazgûl", 371, Settings.NazgulType, {
        { value = "3D", label = "3D", click_function = "Nazgul3D", function_owner = self,
          tooltip = --[[ui:preferences.nazgulModels]]"Use 3D Models for Nazgul." },
        { value = "2D", label = "2D", click_function = "Nazgul2D", function_owner = self,
          tooltip = --[[ui:preferences.nazgulStands]]"Use 2D Stand-Up Models for Nazgul." },
        { value = "Marble", label = --[[ui:preferences.round]]"Round", click_function = "NazgulRound", function_owner = self,
          tooltip = --[[ui:preferences.nazgulRound]]"Use Round Marble Models for Nazgul." },
        { value = "Square", label = --[[ui:preferences.square]]"Square", click_function = "NazgulSquare", function_owner = self,
          tooltip = --[[ui:preferences.nazgulSquare]]"Use Square Marble Models for Nazgul." },
    })
    drawRow(--[[ui:preferences.doom]]"Mount Doom", 456, Settings.MountDoomType, {
        { value = "3D", label = "3D", click_function = "MtDoom3D", function_owner = self,
          tooltip = --[[ui:preferences.doomModel]]"Use 3D Mount Doom Track." },
        { value = "Flat", label = --[[ui:preferences.flat]]"Flat", click_function = "MtDoomFlat", function_owner = self,
          tooltip = --[[ui:preferences.doomFlat]]"Do not use 3D Mount Doom Track." },
    })
    drawRow(--[[ui:preferences.settlements]]"Settlements", 522, Settings.SettlementsType, {
        { value = "3D", label = "3D", click_function = "Settlements3D", function_owner = self,
          tooltip = --[[ui:preferences.townModels]]"Use 3D Settlements." },
        { value = "Flat", label = --[[ui:preferences.flat]]"Flat", click_function = "SettlementsFlat", function_owner = self,
          tooltip = --[[ui:preferences.townFlat]]"Do not use 3D Settlements." },
    })
    drawRow(--[[ui:preferences.dice]]"Dice", 588, Settings.DiceType, {
        { value = "Original", label = --[[ui:preferences.original]]"Original", click_function = "DiceOriginal", function_owner = self,
          tooltip = --[[ui:preferences.originalHint]]"Original Dice Pack: Play with dice that match the original game." },
        { value = "Anniversary", label = --[[ui:preferences.anniversary]]"Anniversary", click_function = "DiceAnniversary", function_owner = self,
          tooltip = --[[ui:preferences.anniversaryHint]]"Anniversary Dice Pack: Play with dice that match the Anniversary Edition." },
    })
    drawRow(--[[ui:preferences.sound]]"Sound effects", 673, Sound, {
        { value = "On", label = --[[ui:preferences.on]]"On", click_function = "SoundEffectsOn", function_owner = self,
          tooltip = --[[ui:preferences.soundOn]]"Play Sound Effects." },
        { value = "Off", label = --[[ui:preferences.off]]"Off", click_function = "SoundEffectsOff", function_owner = self,
          tooltip = --[[ui:preferences.soundOff]]"Mute Sound Effects." },
    })
    drawRow(--[[ui:preferences.scream]]"Nazgûl scream", 739, ScreamSettingType, {
        { value = "Always", label = --[[ui:preferences.always]]"Always", click_function = "ScreamAlways", function_owner = self,
          tooltip = --[[ui:preferences.alwaysHint]]"Play the scream on each region change and Hunt tile draw." },
        { value = "Once", label = --[[ui:preferences.once]]"Once", click_function = "ScreamOnce", function_owner = self,
          tooltip = --[[ui:preferences.onceHint]]"Play the scream when a Nazgûl leaves the reserves." },
        { value = "Never", label = --[[ui:preferences.never]]"Never", click_function = "ScreamNever", function_owner = self,
          tooltip = --[[ui:preferences.neverHint]]"Disable automatic Nazgûl screams." },
    }, Sound == "Off")
    drawRow(--[[ui:preferences.warnings]]"Rule warnings", 805, WarningsSettingType, {
        { value = "On", label = --[[ui:preferences.on]]"On", click_function = "WarningsOn", function_owner = self,
          tooltip = --[[ui:preferences.warnOn]]"Rule Warnings On: Notifies players when certain rules appear to have been broken." },
        { value = "Off", label = --[[ui:preferences.off]]"Off", click_function = "WarningsOff", function_owner = self,
          tooltip = --[[ui:preferences.warnOff]]"Rule Warnings Off: Will not detect rules violations." },
    })

    if ApplySettingsFlag then
        drawButtons(912, {
            { label = --[[ui:preferences.cancel]]"Cancel", click_function = "CancelButton", function_owner = self,
              tooltip = --[[ui:preferences.cancelHint]]"Cancel any changes." },
            { value = "apply", label = --[[ui:preferences.apply]]"Apply", click_function = "ApplyButton", function_owner = self,
              tooltip = --[[ui:preferences.applyHint]]"Apply the selected preferences." },
        }, "apply")
    end
end

local function showApplying()
    self.clearButtons()
    caption(--[[ui:preferences.wait]]"Please Wait\nApplying Preferences", 500, 500, 120, colors.text)
end

function NewCharacters3D()
    function Characters3DCoroutine()
        showApplying()
        Settings.CharactersType = "3D"
        local ObjList = {}
        for _, Item in pairs(getObjectFromGUID("0e5fd1")).getObjects() do
            if string.find(Item.description, "3D;") ~= nil then
                if string.find(Item.description, "Minion;") ~= nil or string.find(Item.description, "Character;") ~= nil then
                    table.insert(ObjList, Item.guid)
                end
            end
        end

        coroutine.yield(0)

        UpdatePanel()
    end

    startLuaCoroutine(self, "Characters3DCoroutine")
end

function Characters3D()
    Settings.CharactersType = "3D"
    ApplySettingsFlag = true
    UpdatePanel()
end

function Characters2D()
    Settings.CharactersType = "2D"
    ApplySettingsFlag = true
    UpdatePanel()
end

function CharactersSquare()
    Settings.CharactersType = "Square"
    ApplySettingsFlag = true
    UpdatePanel()
end

function Nazgul3D()
    Settings.NazgulType = "3D"
    ApplySettingsFlag = true
    UpdatePanel()
end

function Nazgul2D()
    Settings.NazgulType = "2D"
    ApplySettingsFlag = true
    UpdatePanel()
end

function NazgulRound()
    Settings.NazgulType = "Marble"
    ApplySettingsFlag = true
    UpdatePanel()
end

function NazgulSquare()
    Settings.NazgulType = "Square"
    ApplySettingsFlag = true
    UpdatePanel()
end

function Armies3D()
    Settings.ArmiesType = "3D"
    ApplySettingsFlag = true
    UpdatePanel()
end

function Armies2D()
    Settings.ArmiesType = "2D"
    ApplySettingsFlag = true
    UpdatePanel()
end

function ArmiesRound()
    Settings.ArmiesType = "Marble"
    ApplySettingsFlag = true
    UpdatePanel()
end

function Factions3D()
    Settings.FactionsType = "3D"
    ApplySettingsFlag = true
    UpdatePanel()
end

function Factions2D()
    Settings.FactionsType = "2D"
    ApplySettingsFlag = true
    UpdatePanel()
end

function FactionsRound()
    Settings.FactionsType = "Marble"
    ApplySettingsFlag = true
    UpdatePanel()
end

function MtDoom3D()
    Settings.MountDoomType = "3D"
    ApplySettingsFlag = true
    UpdatePanel()
end

function MtDoomFlat()
    Settings.MountDoomType = "Flat"
    ApplySettingsFlag = true
    UpdatePanel()
end

function Settlements3D()
    Settings.SettlementsType = "3D"
    ApplySettingsFlag = true
    UpdatePanel()
end

function SettlementsFlat()
    Settings.SettlementsType = "Flat"
    ApplySettingsFlag = true
    UpdatePanel()
end

function SoundEffectsOn()
    Sound = "On"
    ApplySettingsFlag = true
    UpdatePanel()
end

function SoundEffectsOff()
    Sound = "Off"
    ApplySettingsFlag = true
    UpdatePanel()
end

function ScreamAlways()
    ScreamSettingType = "Always"
    ApplySettingsFlag = true
    UpdatePanel()
end

function ScreamOnce()
    ScreamSettingType = "Once"
    ApplySettingsFlag = true
    UpdatePanel()
end

function ScreamNever()
    ScreamSettingType = "Never"
    ApplySettingsFlag = true
    UpdatePanel()
end

function WarningsOn()
    WarningsSettingType = "On"
    ApplySettingsFlag = true
    UpdatePanel()
end

function WarningsOff()
    WarningsSettingType = "Off"
    ApplySettingsFlag = true
    UpdatePanel()
end

function DiceOriginal()
    Settings.DiceType = "Original"
    ApplySettingsFlag = true
    UpdatePanel()
end

function DiceAnniversary()
    Settings.DiceType = "Anniversary"
    ApplySettingsFlag = true
    UpdatePanel()
end

function CancelButton()
    InitPreferences()
end

function ApplyButton()
    showApplying()

    function ApplyPreferencesCoroutine()
        coroutine.yield(0)
        --get out new figurine templates
        local ComponentBag = getObjectFromGUID("0e5fd1")
        local AllObjects = getAllObjects()

        UpdateArmies(ComponentBag, AllObjects)
        UpdateCharacters(ComponentBag, AllObjects)
        UpdateFactions(ComponentBag, AllObjects)
        UpdateNazgul(ComponentBag, AllObjects)

        UpdateSettlements(AllObjects)
        UpdateDices(AllObjects)

        coroutine.yield(0)
        UpdateMountDoom()

        Global.call("UpdateIDs")
        RecordPreferences()
        coroutine.yield(0)

        ApplySettingsFlag = false
        printToAll(--[[ui:preferences.done]]"Changes to Preferences Completed.")

        UpdateSettingsCache()
        UpdatePanel()
        return 1
    end

    startLuaCoroutine(self, "ApplyPreferencesCoroutine")
end

function ReplaceObjects(ComponentBag, AllObjects, SearchConfig, SettingType)
    local roles = Global.call("GetIDs").TemplateRoles
    coroutine.yield(0)

    local TemplateGuidList = GetObjectFromComponentBag(ComponentBag, SearchConfig, SettingType)
    coroutine.yield(0)

    for _, guid in pairs(TemplateGuidList) do
        local Template = getObjectFromGUID(guid)
        local role = roles[guid]
        local unit = unitRole(Template.getDescription())
        printToAll(--[[text:preferences.updating]]"Updating " .. Template.getName()--[[/text]])

        -- go through all objects and look for those to replace
        for _, Obj in pairs(AllObjects) do
            local NewObj = nil
            local position = nil
            local current

            if Obj == nil then
                goto continue
            end

            if not ObjectIsFigurine(Obj) then
                goto continue
            end

            current = roles[Obj.getGUID()] or Obj.getDescription():match("Role:(%w+);")
            if role ~= current or (not role and (not unit or unitRole(Obj.getDescription()) ~= unit)) then
                goto continue
            end

            if Template.getDescription() == Obj.getDescription() or
                (role and Obj.getDescription():find(";" .. SettingType .. ";", 1, true)) then
                goto continue
            end

            position = Obj.getPosition()
            NewObj = Template.clone({ position })
            if unit then NewObj.setGMNotes(Obj.getGMNotes()) end
            if role then
                local description = Obj.getDescription():gsub(";3D;", ";" .. SettingType .. ";")
                    :gsub(";2D;", ";" .. SettingType .. ";"):gsub(";Square;", ";" .. SettingType .. ";")
                if not description:find("Role:", 1, true) then description = description .. "Role:" .. role .. ";" end
                NewObj.setDescription(description)
                NewObj.setGMNotes(Obj.getGMNotes())
                NewObj.setName(Obj.getName())
            end
            NewObj.setLock(false)
            NewObj.setPosition({ position.x, position.y + 1, position.z })
            NewObj.setLuaScript(Obj.getLuaScript())
            Obj.destruct()

            ::continue::
        end

        ComponentBag.putObject(Template)
        coroutine.yield(0)
    end
end

function GetObjectFromComponentBag(ComponentBag, SearchConfig, SettingType)
    local SearchList = {}
    local hasPatterns = false

    for _, Item in pairs(ComponentBag.getObjects()) do
        if Item.description == nil then
            goto continue
        end

        if SearchConfig.ExcludingRole ~= nil and unitRole(Item.description) == SearchConfig.ExcludingRole then
            goto continue
        end

        if SearchConfig.IncludingRole ~= nil and unitRole(Item.description) ~= SearchConfig.IncludingRole then
            goto continue
        end

        -- should be same type as setting
        if not matchesModel(Item.description, SettingType) then
            goto continue
        end

        hasPatterns = HasPatternsInDescription(Item.description, SearchConfig.Patterns)
        if not hasPatterns then
            goto continue
        end

        print("Found Object - " .. Item.guid)
        table.insert(SearchList, Item)

        ::continue::
    end

    local OffsetX = 80
    local TemplateList = {}

    for _, Item in pairs(SearchList) do
        OffsetX = OffsetX - 1
        local templateObj = ComponentBag.takeObject({
            guid = Item.guid,
            smooth = false,
            position = { OffsetX, -2, -60 },
            rotation = { 0, 180, 0 }
        })

        coroutine.yield(0)
        templateObj.setLock(true)
        local zPosition = -60 - SearchConfig.PositionOffset;
        templateObj.setPosition({ OffsetX, -2, zPosition })
        templateObj.setRotation({ 0, 180, 0 })
        table.insert(TemplateList, templateObj.getGUID())
    end

    return TemplateList
end

function HasPatternsInDescription(Description, Patterns)
    for _, Pattern in pairs(Patterns) do
        if string.find(Description, Pattern) ~= nil then
            return true
        end
    end

    return false
end

function UpdateArmies(ComponentBag, AllObjects)
    if Settings.ArmiesType == SettingsCache.ArmiesType then
        return
    end

    printToAll(--[[ui:preferences.updateArmies]]"Updating Armies")
    ReplaceObjects(ComponentBag, AllObjects, ArmiesSearchConfig, Settings.ArmiesType)
end

function UpdateCharacters(ComponentBag, AllObjects)
    if Settings.CharactersType == SettingsCache.CharactersType then
        return
    end

    printToAll(--[[ui:preferences.updateCharacters]]"Updating Characters")
    ReplaceObjects(ComponentBag, AllObjects, CharactersSearchConfig, Settings.CharactersType)
end

function UpdateFactions(ComponentBag, AllObjects)
    if Settings.FactionsType == SettingsCache.FactionsType then
        return
    end

    printToAll(--[[ui:preferences.updateFactions]]"Updating Factions")
    ReplaceObjects(ComponentBag, AllObjects, FactionsSearchConfig, Settings.FactionsType)
end

function UpdateNazgul(ComponentBag, AllObjects)
    if Settings.NazgulType == SettingsCache.NazgulType then
        return
    end

    printToAll(--[[ui:preferences.updateNazgul]]"Updating Nazgul")
    ReplaceObjects(ComponentBag, AllObjects, NazgulSearchConfig, Settings.NazgulType)
end

function UpdateSettlements(AllObjects)
    if Settings.SettlementsType == SettingsCache.SettlementsType then
        return
    end

    printToAll(--[[ui:preferences.updateSettlements]]"Updating Settlements")

    for _, Obj in pairs(AllObjects) do
        local result = TryUpdateSettlementObject(Obj)

        if result then
            coroutine.yield(0)
        end
    end
end

function UpdateDices(AllObjects)
    if Settings.DiceType == SettingsCache.DiceType then
        return
    end

    printToAll(--[[ui:preferences.updateDice]]"Updating Dices")

    for _, Obj in pairs(AllObjects) do
        local result = TryUpdateDiceObject(Obj)

        if result ~= nil then
            coroutine.yield(0)
        end
    end
end

function TryUpdateSettlementObject(Obj)
    if ObjectIsUnit(Obj) then
        return false
    end

    if not (Obj.type == "Tile" and Obj.getLock) then
        return false
    end

    local description = Obj.getDescription()

    if string.find(description, "Stronghold;") then
        UpdateSettlementObject(Obj, SettlementsConfigs.Stronghold)
        return true
    elseif string.find(description, "City;") then
        UpdateSettlementObject(Obj, SettlementsConfigs.City)
        return true
    elseif Obj.getGMNotes():find("Fortification;", 1, true) then
        UpdateSettlementObject(Obj, SettlementsConfigs.Fortification)
        return true
    end

    return false
end

function UpdateSettlementObject(Obj, Config)
    Obj.setRotationSmooth({ 0, 180, 0 }, false, false)

    if Settings.SettlementsType == "3D" then
        Obj.setPosition({ Obj.getPosition().x, Config.PositionY_3D, Obj.getPosition().z })

        local conflictedObjects =
            Physics.cast(
                {
                    origin = Obj.getPosition(),
                    direction = { 0, 1, 0 },
                    type = 3,
                    size = Config.Size,
                    orientation = { 0, 0, 0 },
                    max_distance = 0,
                    debug = true
                }
            )

        for _, SubObj in pairs(conflictedObjects) do
            if SubObj.hit_object.getLock() == false then
                SubObj.hit_object.translate({ 0, 1, 0 })
            end
        end
    else
        Obj.setPositionSmooth({ Obj.getPosition().x, Config.PositionY_Flat, Obj.getPosition().z }, false, false)
    end
end

function TryUpdateDiceObject(OldDiceObj)
    if ObjectIsUnit(OldDiceObj) then
        return false
    end

    if OldDiceObj.type ~= "Dice" then
        return false
    end

    local description = OldDiceObj.getDescription()

    local newDiceObj = nil
    local isAnniversaryDiceObject = string.find(description, "Anniversary;") ~= nil
    local isAnniversarySetting = Settings.DiceType == "Anniversary"
    local needSwap = isAnniversaryDiceObject ~= isAnniversarySetting

    if not needSwap then
        return nil
    end

    --look in dice bag for replacement
    local ComponentBag = getObjectFromGUID("0e5fd1")

    local isSameDescription = false
    local isAnniversaryDice = false

    for _, Item in pairs(ComponentBag.getObjects()) do
        --match? same description (except anniversary tag) and either anniversary or not anniversary
        isSameDescription =
            string.gsub(description, "Anniversary;", "") == string.gsub(Item.description, "Anniversary;", "")

        if not isSameDescription then
            goto continue
        end

        isAnniversaryDice = string.find(Item.description, "Anniversary;") ~= nil

        if isAnniversarySetting ~= isAnniversaryDice then
            goto continue
        end

        newDiceObj = ComponentBag.takeObject(
            {
                guid = Item.guid,
                position = OldDiceObj.getPosition(),
                rotation = OldDiceObj.getRotation(),
                smooth = true
            }
        )

        coroutine.yield(0)
        Global.call("SetDiceFace", { Dice = newDiceObj, Value = OldDiceObj.getRotationValue() })

        ComponentBag.putObject(OldDiceObj)
        coroutine.yield(0)

        ::continue::
    end

    return newDiceObj
end

function UpdateMountDoom()
    if Settings.MountDoomType == SettingsCache.MountDoomType then
        return
    end

    local graveBag = getObjectFromGUID(GraveBagId)
    local mountDoomId = "03e684"

    if Settings.MountDoomType == "Flat" then
        local mountDoomObject = getObjectFromGUID(mountDoomId)
        graveBag.putObject(mountDoomObject)
    else
        graveBag.takeObject(
            { smooth = false, guid = mountDoomId, position = { 24.8, 1, -9.85 }, rotation = { 0, 180, 0 } }
        )
    end

    coroutine.yield(0)
end

function RecordPreferences()
    --record settings
    Global.call("SetRulesWarnings", { enabled = WarningsSettingType == "On" })
    local Notes = ""
    Notes = Notes .. "Characters:" .. Settings.CharactersType .. ";"
    Notes = Notes .. "Nazgul:" .. Settings.NazgulType .. ";"
    Notes = Notes .. "Armies:" .. Settings.ArmiesType .. ";"
    Notes = Notes .. "Factions:" .. Settings.FactionsType .. ";"
    if ModelLockSetting then
        Notes = Notes .. "ModelLock:1;"
    end
    -- if models locked.
    Notes = Notes .. "MtDoom:" .. Settings.MountDoomType .. ";"
    Notes = Notes .. "Settlements:" .. Settings.SettlementsType .. ";"
    local muted = Global.call("SetMute", { muted = Sound == "Off", fromPreferences = true })
    Sound = muted and "Off" or "On"
    Notes = Notes .. "Sound:" .. Sound .. ";"
    Scream = ScreamSettingType
    Notes = Notes .. "Scream:" .. ScreamSettingType .. ";"
    Notes = Notes .. "Warnings:" .. WarningsSettingType .. ";"
    Notes = Notes .. "Dice:" .. Settings.DiceType .. ";"
    self.setGMNotes(Notes)
end

function ObjectIsFigurine(Obj)
    return Obj.type == "Figurine" or Obj.type == "rpgFigurine" or Obj.type == "Tileset"
end

function ObjectIsUnit(Obj)
    local description = Obj.getDescription()
    return string.find(description, "Character;") ~= nil or
        string.find(description, "Minion;") ~= nil or
        string.find(description, "Faction;") ~= nil or
        string.find(description, "Regular;") ~= nil or
        string.find(description, "Elite;") ~= nil or
        string.find(description, "Leader;") ~= nil
end
