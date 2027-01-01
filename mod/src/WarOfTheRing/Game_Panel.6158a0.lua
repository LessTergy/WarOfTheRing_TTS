require('!/DiceRole')
-- luacheck: read globals diceRole diceCaption
require('!/UnitRole')
require('!/ArmySpawnController')
require('!/CharacterSpawnController')

local CompactMode = false
local guideID
local FreePeoplesVP = 0
local ShadowVP = 0
local CorruptionTrack = 0
local FellowshipTrack = 0
local recoveredMovementDice = 0
local ShadowHuntDiceCount = 0
local Round = 0

-- colors
local Colors = {
    ButtonSelected = { 1, 1, 0 },
    White = { 1, 1, 1 }
}

--expansions
local LordsOfMiddleEarth = false
local WarriorsOfMiddleEarth = false
local KingsOfMiddleEarth = false
local TheFateOfErebor = false
local TheFateOfErebor_NewCities = true
local HuntForTheRing = false
local TheBreakingOfTheFellowship = false
local AddTreebeardPromo = false
local FlagsString = "" --WoME;LoME;KoME;TFoE;BotF;HftR;

local pendingBotFCharacters
local StepType = {
    Empty = "",
    BeginMenu = "BeginMenu",
    PlayersMenu = "PlayersMenu",
    ExpansionMenu = "ExpansionMenu",
    SetupUnits = "SetupUnits",
    HuntForTheRingMenu = "HuntForTheRingMenu",
    TheFateOfEreborMenu = "TheFateOfEreborMenu",
    TreebeardPromoMenu = "TreebeardPromoMenu",
    StartingGuideMenu = "StartingGuideMenu",
    SetupExpansions = "SetupExpansions",
    AlternateCompanionsMenu = "AlternateCompanionsMenu",
    SetupCompanions = "SetupCompanions",
    SetupCompleteMenu = "SetupCompleteMenu",
    StartTurn = "StartTurn",
    Phase1 = "Phase1",
    Phase1_BotF_FreePeoplesDrawMenu = "Phase1_BotF_FreePeoplesDrawMenu",
    Phase1_BotF_ShadowDrawMenu = "Phase1_BotF_ShadowDrawMenu",
    Phase1_BotF_GondorDrawMenu = "Phase1_BotF_GondorDrawMenu",
    Phase1_BotF_RohanDrawMenu = "Phase1_BotF_RohanDrawMenu",
    Phase1_BotF_TheWitchKingDrawMenu = "Phase1_BotF_TheWitchKingDrawMenu",
    Phase1_BotF_SarumanDrawMenu = "Phase1_BotF_SarumanDrawMenu",
    Phase1_GondorDrawMenu = "Phase1_GondorDrawMenu",
    Phase1_RohanDrawMenu = "Phase1_RohanDrawMenu",
    Phase1_TheWitchKingDrawMenu = "Phase1_TheWitchKingDrawMenu",
    Phase1_SarumanDrawMenu = "Phase1_SarumanDrawMenu",
    Phase2 = "Phase2",
    Phase3 = "Phase3",
    Phase4 = "Phase4",
    Phase5 = "Phase5",
    Phase6 = "Phase6",
    EndTurn = "EndTurn",
    BasicMenu = "BasicMenu",
    KillGamePanel = "KillGamePanel"
}

Step = StepType.Empty
NextStep = StepType.Empty

local VersusType = {
    OneVersusOne = "1v1",
    OneVersusTwo = "1v2",
    TwoVersusTwo = "2v2"
}
local VersusMode = VersusType.OneVersusOne

--Bags
local GraveBagId = "416864"

local function leadingPlayers()
    local second = Turn % 2 == 0
    return second and VersusMode == VersusType.TwoVersusTwo and "Green" or "Blue",
        second and VersusMode ~= VersusType.OneVersusOne and "Yellow" or "Red"
end

local CompanionNames = {
    "Gandalf the Grey: The Grey Wanderer",
    "Strider: Ranger of the North",
    "Legolas: Son of Thranduil",
    "Gimli: Son of Gloin",
    "Boromir: Son of Denethor",
    "Peregrin Took: Hobbit Companion",
    "Meriadoc Brandybuck: Hobbit Companion",
}

local FellowshipCount = 8

local ShadowDicePool = {} --pool of dice rolled
local FreePeoplesDicePool = {} --pool of dice rolled
local HuntBoxShadowDiceArray = {}
local HuntBoxFreePeoplesDiceArray = {}

Spots = {
    GamePanel = {
        All = { Position = { 54, 13, 0 }, Rotation = { 90, 270, 0 }, Scale = { 7, 1, 7 } },
        FreePeoples = { Position = { 0, 12, 25 }, Rotation = { 90, 0, 0 }, Scale = { 5, 1, 5 } },
        Shadow = { Position = { 0, 12, -25 }, Rotation = { 90, 0, 180 }, Scale = { 5, 1, 5 } },
        Gondor = { Position = { -14, 12, 25 }, Rotation = { 90, 0, 0 }, Scale = { 5, 1, 5 } },
        Rohan = { Position = { 14, 12, 25 }, Rotation = { 90, 0, 0 }, Scale = { 5, 1, 5 } },
        TheWitchKing = { Position = { 14, 12, -25 }, Rotation = { 90, 0, 180 }, Scale = { 5, 1, 5 } },
        Saruman = { Position = { -14, 12, -25 }, Rotation = { 90, 0, 180 }, Scale = { 5, 1, 5 } }
    },
    ElvenRings = { { -17.2, 1.01, 23.50 }, { -19.00, 1.01, 23.50 }, { -20.4, 1.01, 23.50 } },
    FreePeoplesCharacterEventDeck = { -34.00, 1.11, 20.5 },
    ShadowCharacterEventDeck = { 27.95, 1.11, -20.3 },
    FreePeoplesStrategyEventDeck = { -28.35, 1.11, 20.5 },
    ShadowStrategyEventDeck = { 33.45, 1.11, -20.3 },
    FreePeoplesFactionDeck = { -40.65, 1.09, 20.5 },
    ShadowFactionDeck = { 40.10, 1.09, -20.3 },
    LeadingPlayerGondor = { -18, 1.01, 65.6 },
    LeadingPlayerRohan = { 31.5, 1.01, 65.6 },
    LeadingPlayerWitchKing = { 17.5, 1.01, -65.6 },
    LeadingPlayerSaruman = { -30.5, 1.01, -65.6 },
    ShadowDiceBox = {
        { -52,   1.78, -28.5 },
        { -49.5, 1.78, -28.5 },
        { -47,   1.78, -28.5 },
        { -52,   1.78, -31 },
        { -49.5, 1.78, -31 },
        { -47,   1.78, -31 },
        { -52,   1.78, -33.5 },
        { -49.5, 1.78, -33.5 },
        { -47,   1.78, -33.5 },
        { -52.5, 1.78, -35.5 },
        { -50.5, 1.78, -35.5 },
        { -48.5, 1.78, -35.55 },
        { -46.5, 1.78, -35.5 }
    },
    FreePeoplesDiceBox = {
        { -52,   1.78, 28.5 },
        { -49.5, 1.78, 28.5 },
        { -47,   1.78, 28.5 },
        { -52,   1.78, 31 },
        { -49.5, 1.78, 31 },
        { -47,   1.78, 31 },
        { -52,   1.78, 33.5 },
        { -49.5, 1.78, 33.5 },
        { -47,   1.78, 33.5 },
        { -49.5, 1.78, 32.75 },
        { -47.5, 1.78, 35.75 }
    },
    ShadowDiceOut = {
        { -51.5, 3, -41.75 },
        { -49.5, 3, -41.75 },
        { -47.5, 3, -41.75 },
        { -51.5, 3, -43.75 },
        { -49.5, 3, -43.75 },
        { -47.5, 3, -43.75 },
        { -51.5, 3, -45.75 },
        { -49.5, 3, -45.75 },
        { -47.5, 3, -45.75 },
        { -51.5, 3, -47.75 },
        { -49.5, 3, -47.75 },
        { -47.5, 3, -47.75 },
        { -51.5, 3, -49.75 }
    },
    FreePeoplesDiceOut = {
        { -51.5, 3, 41.75 },
        { -49.5, 3, 41.75 },
        { -47.5, 3, 41.75 },
        { -51.5, 3, 43.75 },
        { -49.5, 3, 43.75 },
        { -47.5, 3, 43.75 },
        { -51.5, 3, 45.75 },
        { -49.5, 3, 45.75 },
        { -47.5, 3, 45.75 },
        { -51.5, 3, 47.75 },
        { -49.5, 3, 47.75 },
        { -47.5, 3, 47.75 },
        { -51.5, 3, 49.75 }
    },
    ShadowHuntBoxDice = {
        { -30.8,  3, -18.3 },
        { -29.45, 3, -18.3 },
        { -28.1,  3, -18.3 },
        { -30.8,  3, -19.7 },
        { -29.45, 3, -19.7 },
        { -28.1,  3, -19.7 },
        { -30.8,  3, -21.1 },
        { -29.45, 3, -21.1 },
        { -28.1,  3, -21.1 },
        { -30.8,  3, -22.5 },
        { -29.45, 3, -22.5 },
        { -28.1,  3, -22.5 },
        { -30.8,  3, -23.85 },
        { -29.45, 3, -23.85 },
        { -28.1,  3, -23.85 },
        { -32.15, 3, -23.85 }
    },
    FreePeoplesHuntBoxDice = {
        { -35.2, 3, -18.3 },
        { -33.8, 3, -18.3 },
        { -32.4, 3, -18.3 },
        { -35.2, 3, -19.7 },
        { -33.8, 3, -19.7 },
        { -32.4, 3, -19.7 },
        { -35.2, 3, -21.1 },
        { -33.8, 3, -21.1 },
        { -32.4, 3, -21.1 }
    },
    CompactFreePeoplesUsedDice = {
        { -7.5, 1.6, -30 },
        { -5,   1.6, -30 },
        { -2.5, 1.6, -30 },
        { -7.5, 1.6, -32 },
        { -5,   1.6, -32 },
        { -2.5, 1.6, -32 },
        { -7.5, 1.6, -34 },
        { -5,   1.6, -34 },
        { -2.5, 1.6, -34 },
        { -7.5, 1.6, -36 }
    },
    CompactFreePeoplesDiceLine = {
        { -9.5,  1.6, -25.6 },
        { -7.75, 1.6, -25.6 },
        { -6,    1.6, -25.6 },
        { -4.2,  1.6, -25.6 },
        { -2.5,  1.6, -25.6 },
        { -9.5,  1.6, -27.35 },
        { -7.75, 1.6, -27.35 },
        { -6,    1.6, -27.35 },
        { -4.25, 1.6, -27.35 },
        { -2.5,  1.6, -27.35 }
    },
    CompactShadowUsedDice = {
        { 1,   1.6, -30 },
        { 3.1, 1.6, -30 },
        { 5.2, 1.6, -30 },
        { 7.3, 1.6, -30 },
        { 1,   1.6, -32 },
        { 3.1, 1.6, -32 },
        { 5.2, 1.6, -32 },
        { 7.3, 1.6, -32 },
        { 1,   1.6, -34 },
        { 3.1, 1.6, -34 },
        { 5.2, 1.6, -34 },
        { 7.3, 1.6, -34 },
        { 7.3, 1.6, -36 }
    },
    CompactShadowDiceLine = {
        { 0.5,  1.6, -25.6 },
        { 2.25, 1.6, -25.6 },
        { 4,    1.6, -25.6 },
        { 5.75, 1.6, -25.6 },
        { 7.5,  1.6, -25.6 },
        { 9.25, 1.6, -25.6 },
        { 11,   1.6, -25.6 },
        { 0.5,  1.6, -27.35 },
        { 2.25, 1.6, -27.35 },
        { 4,    1.6, -27.35 },
        { 5.75, 1.6, -27.35 },
        { 7.5,  1.6, -27.35 },
        { 9.25, 1.6, -27.35 },
        { 11,   1.6, -27.35 }
    }
}

local resuming = false

local function savePanelState()
    local layout = CompactMode and "Compact;" or ""
    self.setDescription("Panel;Round:" .. Round .. ";Phase:" .. Phase .. ";Turn:" .. Turn ..
        ";Step:" .. Step .. ";Versus:" .. VersusMode .. ";" .. FlagsString .. layout)
end

local function savedMode()
    local mode = ReadTag({ Text = self.getDescription(), Var = "Versus" })
    if CompactMode then return VersusType.OneVersusOne end
    if mode ~= "" then
        for _, valid in pairs(VersusType) do
            if mode == valid then return mode end
        end
        return nil
    end

    -- Before confirmation all four hands still exist, regardless of the choice.
    if NextStep == StepType.Empty or NextStep == StepType.BeginMenu or NextStep == StepType.PlayersMenu then
        return VersusType.OneVersusOne
    end
    local seats = Global.call("GetHandSeats")
    if not seats.Blue or not seats.Red or (seats.Green and not seats.Yellow) then return nil end
    if seats.Green then return VersusType.TwoVersusTwo end
    if seats.Yellow then return VersusType.OneVersusTwo end
    return VersusType.OneVersusOne
end

local function resumePanel(mode)
    VersusMode = mode
    Global.setVar("Round", Round)
    Global.setVar("Turn", Turn)
    Global.setVar("Phase", Phase)
    resuming = true
    startLuaCoroutine(self, "MainCoroutine")
end

local function askForMode()
    -- Keep NextStep and the original description intact. Setup would delete hands.
    self.clearButtons()
    self.createButton(CreateTextData(--[[ui:setup.resume]]"Select the original player mode to resume", 90, -1))
    local duel = CreateButton(VersusType.OneVersusOne, 100, 1600, 200, -0.4)
    local three = CreateButton(VersusType.OneVersusTwo, 100, 1600, 200, 0.1)
    local four = CreateButton(VersusType.TwoVersusTwo, 100, 1600, 200, 0.6)
    duel.click_function = "Restore1v1"
    three.click_function = "Restore1v2"
    four.click_function = "Restore2v2"
    self.createButton(duel)
    self.createButton(three)
    self.createButton(four)

    local function confirm(mode)
        if VersusMode then return end
        self.clearButtons()
        resumePanel(mode)
    end
    function Restore1v1() confirm(VersusType.OneVersusOne) end
    function Restore1v2() confirm(VersusType.OneVersusTwo) end
    function Restore2v2() confirm(VersusType.TwoVersusTwo) end
end

function onLoad()
    if Player.White.seated then
        Player.White.changeColor("Grey")
    end

    --detect round,Phase, and Step
    Round = tonumber(ReadTag({ Text = self.getDescription(), Var = "Round", Default = 0 })) or 0
    Phase = tonumber(ReadTag({ Text = self.getDescription(), Var = "Phase", Default = 0 })) or 0
    Turn = tonumber(ReadTag({ Text = self.getDescription(), Var = "Turn", Default = 0 })) or 0
    NextStep = ReadTag({ Text = self.getDescription(), Var = "Step", Default = "" })
    Global.call("RestoreMute")

    pendingBotFCharacters = tonumber(ReadTag({ Text = self.getDescription(), Var = "BotFCharacters" }))

    --detect expansions
    LordsOfMiddleEarth = string.find(self.getDescription(), "LoME;") ~= nil
    WarriorsOfMiddleEarth = string.find(self.getDescription(), "WoME;") ~= nil
    KingsOfMiddleEarth = string.find(self.getDescription(), "KoME;") ~= nil
    TheFateOfErebor = string.find(self.getDescription(), "TFoE;") ~= nil
    TheBreakingOfTheFellowship = string.find(self.getDescription(), "BotF;") ~= nil
    HuntForTheRing = string.find(self.getDescription(), "HftR;") ~= nil

    CompactMode = string.find(self.getDescription(), "Compact;") ~= nil

    -- update compactmode data
    if CompactMode and NextStep ~= StepType.PlayersMenu then
        print(--[[ui:setup.compactOn]]"Compact Mode: ON")
        local GlobalSpots = Global.getTable("Spots")
        GlobalSpots.CompanionCards.Separated = GlobalSpots.Compact.CompanionCards.Separated
        GlobalSpots.CompanionCards.Searched = GlobalSpots.Compact.CompanionCards.Searched
        Global.setTable("Spots", GlobalSpots)
        Spots.ShadowDiceBox = Spots.CompactShadowUsedDice
        Spots.FreePeoplesDiceBox = Spots.CompactFreePeoplesUsedDice
    end

    UpdateFlags()

    --initialize components
    Global.call("UpdateIDs")
    local mode = savedMode()
    if mode then
        resumePanel(mode)
    else
        VersusMode = nil
        askForMode()
    end
end

function onPlayerChangeColor(PlayerColor)
    if Step == StepType.BeginMenu then
        Step = StepType.Empty
    end
end

function MainCoroutine()
    repeat
        coroutine.yield(0)

        if Step == StepType.Empty then
            startLuaCoroutine(self, "ProcessNextStep")
        end
    until false
    return 1
end

function ProcessNextStep()
    coroutine.yield(0)
    log("ProcessNextStep:" .. NextStep)

    Step = NextStep
    savePanelState()

    --assume new game setup
    if Step == StepType.Empty then
        NextStep = StepType.BeginMenu
        Step = StepType.Empty
    elseif Step == StepType.BeginMenu then
        CreateBeginMenu()
    elseif Step == StepType.PlayersMenu then
        CreatePlayersMenu()
    elseif Step == StepType.ExpansionMenu then
        CreateExpansionMenu()
    elseif Step == StepType.SetupUnits then
        UnitsSetupStep()
    elseif Step == StepType.HuntForTheRingMenu then
        CreateHuntForTheRingMenu()
    elseif Step == StepType.TheFateOfEreborMenu then
        CreateTFoEMenu()
    elseif Step == StepType.TreebeardPromoMenu then
        CreateTreebeardPromoMenu()
    elseif Step == StepType.StartingGuideMenu then
        CreateStartingGuideMenu()
    elseif Step == StepType.SetupExpansions then
        SetupExpansionsStep()
    elseif Step == StepType.AlternateCompanionsMenu then
        CreateAlternateCompanionMenu()
    elseif Step == StepType.SetupCompanions then
        SetupCompanionsStep()
    elseif Step == StepType.SetupCompleteMenu then
        CreateSetupCompleteMenu()
    elseif Step == StepType.StartTurn then
        StartTurnStep()
    elseif Step == StepType.Phase1 then
        Phase1_Step()
    elseif Step == StepType.Phase1_BotF_FreePeoplesDrawMenu then
        Phase1_BotF_FP_DrawMenu()
    elseif Step == StepType.Phase1_BotF_ShadowDrawMenu then
        Phase1_BotF_SH_DrawMenu()
    elseif Step == StepType.Phase1_BotF_GondorDrawMenu then
        Phase1_BotF_GondorPlayer_DrawMenu()
    elseif Step == StepType.Phase1_BotF_RohanDrawMenu then
        Phase1_BotF_RohanPlayer_DrawMenu()
    elseif Step == StepType.Phase1_BotF_TheWitchKingDrawMenu then
        Phase1_BotF_TheWitchKingPlayer_DrawMenu()
    elseif Step == StepType.Phase1_BotF_SarumanDrawMenu then
        Phase1_BotF_SarumanPlayer_DrawMenu()
    elseif Step == StepType.Phase1_GondorDrawMenu then
        Phase1_GondorPlayer_DrawMenu()
    elseif Step == StepType.Phase1_RohanDrawMenu then
        Phase1_RohanPlayer_DrawMenu()
    elseif Step == StepType.Phase1_TheWitchKingDrawMenu then
        Phase1_TheWitchKingPlayer_DrawMenu()
    elseif Step == StepType.Phase1_SarumanDrawMenu then
        Phase1_SarumanPlayer_DrawMenu()
    elseif Step == StepType.Phase2 then
        Phase2_FellowshipStep()
    elseif Step == StepType.Phase3 then
        Phase3_HuntAllocationStep()
    elseif Step == StepType.Phase4 then
        Phase4_ActionRollStep()
    elseif Step == StepType.Phase5 then
        Phase5_ActionResolutionStep()
    elseif Step == StepType.Phase6 then --Victory Check
        Phase6_VictoryCheckStep()
    elseif Step == StepType.EndTurn then
        --end of turn stuff here
        --advance to next step
        NextStep = StepType.StartTurn
        Step = StepType.Empty
    elseif Step == StepType.BasicMenu then
        CreateBasicMenu()
    elseif Step == StepType.KillGamePanel then
        Global.setVar("Scripting", false)
        printToAll(--[[ui:panel.disabled]]"The Game Panel is deleted.  Scripting is disabled.")
        self.destruct()
    end

    -- Existing cards may not fire zone events. Use the phase set by the handler.
    if resuming and Turn > 0 and Step ~= StepType.Phase2 and Step ~= StepType.KillGamePanel then
        Global.call("RefreshHandLimits")
    end
    resuming = false
    return 1
end

function CreateTextData(Text, Size, PositionZ)
    return {
        click_function = "Nothing",
        function_owner = self,
        label = Text,
        position = { 0, 0.1, PositionZ },
        width = 0,
        height = 0,
        font_size = Size,
        font_color = Colors.White
    }
end

function CreateButton(Text, TextSize, Width, Height, PositionZ)
    return {
        click_function = "Nothing",
        function_owner = self,
        label = Text,
        position = { 0, 0.1, PositionZ },
        width = Width,
        height = Height,
        color = Colors.White,
        font_size = TextSize,
        tooltip = ""
    }
end

function CreateToggleButtons(buttons)
    for _, button_data in pairs(buttons) do
        local data = button_data.ButtonData
        data.color = GetButtonColor(button_data.SelectCondition)
        self.createButton(data)
    end
end

function UnitsSetupStep()
    ShowInformationText(--[[ui:setup.units]]"Units Setup:\nPlease Wait\nSpawn Armies and Characters")

    SpawnCharactersBase()
    SpawnArmies()
    Global.call("UpdateIDs")

    NextStep = StepType.HuntForTheRingMenu
    Step = StepType.Empty
end

function CreateSetupCompleteMenu()
    self.clearButtons()

    local scriptingLevelText = CreateTextData(--[[ui:setup.scripts]]"Choose Scripting Level:", 100, -1.3)
    self.createButton(scriptingLevelText)

    local fullScriptsButtonData = CreateButton(--[[ui:setup.full]]"Full Scripted Turns", 150, 1500, 350, -0.5)
    fullScriptsButtonData.click_function = "FullScripts"
    fullScriptsButtonData.tooltip = --[[ui:setup.fullHint]]"Click to play game with full scripting assistance."
    self.createButton(fullScriptsButtonData)

    local basicScriptsButtonData = CreateButton(--[[ui:setup.basic]]"Basic Scripts Only", 150, 1500, 350, 0.5)
    basicScriptsButtonData.click_function = "BasicScripts"
    basicScriptsButtonData.tooltip = --[[ui:setup.basicHint]]"Click to play game with minimal scripting assistance."
    self.createButton(basicScriptsButtonData)

    function FullScripts()
        self.clearButtons()
        NextStep = StepType.StartTurn
        Step = StepType.Empty
    end

    function BasicScripts()
        self.clearButtons()
        NextStep = StepType.BasicMenu
        Step = StepType.Empty
    end

    --Shuffle decks and bags
    local IDs = Global.call("GetIDs")

    getObjectFromGUID(IDs.CompanionBag).shuffle()
    getObjectFromGUID(IDs.HuntTileBag).shuffle()
    getObjectFromGUID(IDs.FreePeoplesCharacterEventDeck).shuffle()
    getObjectFromGUID(IDs.FreePeoplesStrategyEventDeck).shuffle()
    getObjectFromGUID(IDs.ShadowCharacterEventDeck).shuffle()
    getObjectFromGUID(IDs.ShadowStrategyEventDeck).shuffle()
    if WarriorsOfMiddleEarth then
        getObjectFromGUID(IDs.WoME.FreePeoplesFactionDeck).shuffle()
        getObjectFromGUID(IDs.WoME.ShadowFactionDeck).shuffle()
    end

    coroutine.yield(0)
    broadcastToAll(--[[ui:setup.ready]]"Setup Complete!")

    Turn = 0

    UpdateFlags()
end

function UpdateFlags()
    FlagsString = ""

    -- expansions
    if LordsOfMiddleEarth then
        FlagsString = FlagsString .. "LoME;"
    end
    if WarriorsOfMiddleEarth then
        FlagsString = FlagsString .. "WoME;"
    end
    if KingsOfMiddleEarth then
        FlagsString = FlagsString .. "KoME;"
    end
    if TheFateOfErebor then
        FlagsString = FlagsString .. "TFoE;"
    end
    if TheBreakingOfTheFellowship then
        FlagsString = FlagsString .. "BotF;"
    end
    if HuntForTheRing then
        FlagsString = FlagsString .. "HftR;"
    end

    Global.setVar("LordsOfMiddleEarth", LordsOfMiddleEarth)
    Global.setVar("WarriorsOfMiddleEarth", WarriorsOfMiddleEarth)
    Global.setVar("KingsOfMiddleEarth", KingsOfMiddleEarth)
    Global.setVar("TheFateOfErebor", TheFateOfErebor)
    Global.setVar("TheBreakingOfTheFellowship", TheBreakingOfTheFellowship)
    Global.setVar("CompactMode", CompactMode)
end

local seatCaptions = {
    Blue = --[[ui:turn.blue]]"Blue", Green = --[[ui:turn.green]]"Green",
    Red = --[[ui:turn.red]]"Red", Yellow = --[[ui:turn.yellow]]"Yellow"
}

local function seatCaption(color)
    return seatCaptions[color] or color
end

function StartTurnStep()
    local IDs = Global.call("GetIDs")

    -- A saved Start Turn screen already includes the increment.
    if not resuming then
        Round = Round + 1
        Turn = Turn + 1
    end
    Phase = 0

    Global.setVar("Round", Round)
    Global.setVar("Phase", Phase)
    Global.setVar("Turn", Turn)

    savePanelState()

    self.clearButtons()
    local startTurnButtonData = CreateButton(--[[text:turn.start]]"Start Turn " .. Turn--[[/text]], 250, 1600, 400, 0)
    startTurnButtonData.click_function = "StartTurn"
    startTurnButtonData.tooltip = --[[text:turn.startHint]]"Click to Start Turn " .. Turn--[[/text]]
    self.createButton(startTurnButtonData)

    FellowshipTrack = math.floor((getObjectFromGUID("6b62ef").getPosition().x - 5.0) / 1.58)
    CorruptionTrack = math.floor((getObjectFromGUID("abe1b3").getPosition().x - 5.0) / 1.58)
    ShadowVP = math.floor((getObjectFromGUID("976dbc").getPosition().x + 23.65) / 1.64)
    FreePeoplesVP = math.floor((getObjectFromGUID("d0b340").getPosition().x + 23.65) / 1.64)
    if FellowshipTrack < 0 then
        FellowshipTrack = 0
    elseif FellowshipTrack > 12 then
        FellowshipTrack = 12
    end

    if CorruptionTrack < 0 then
        CorruptionTrack = 0
    elseif CorruptionTrack > 12 then
        CorruptionTrack = 12
    end

    if ShadowVP < 0 then
        ShadowVP = 0
    elseif ShadowVP > 10 then
        ShadowVP = 10
    end

    if FreePeoplesVP < 0 then
        FreePeoplesVP = 0
    elseif FreePeoplesVP > 10 then
        FreePeoplesVP = 10
    end

    local statInformationText = CreateTextData("", 75, -0.9)
    statInformationText.label =
        --[[text:turn.stats]]"Fellowship Track: " .. FellowshipTrack ..
        "\nCorruption Track: " .. CorruptionTrack ..
        "\n\nShadow Victory Points: " .. ShadowVP .. " of 10" ..
        "\nFree Peoples Victory Points: " .. FreePeoplesVP .. " of 4"--[[/text]]
    statInformationText.font_color = { 0.9, 0.9, 0.9 }

    self.createButton(statInformationText)

    function StartTurn()
        printToAll(--[[text:turn.started]]"Turn " .. Turn .. " has started."--[[/text]])
        local fp, shadow = leadingPlayers()
        if VersusMode == VersusType.TwoVersusTwo then
            local spot = fp == "Blue" and Spots.LeadingPlayerGondor or Spots.LeadingPlayerRohan
            local name = fp == "Blue" and --[[ui:turn.gondor]]"Gondor" or --[[ui:turn.rohan]]"Rohan"
            getObjectFromGUID(IDs.FreePeoplesLeaderToken).setPositionSmooth(spot, false, false)
            printToAll(--[[text:turn.leaderFree]]name .. " Player (" .. seatCaption(fp) .. ") has the Free Peoples Leading Player Token."--[[/text]], Player[fp].color)
        end
        if VersusMode ~= VersusType.OneVersusOne then
            local spot = shadow == "Red" and Spots.LeadingPlayerWitchKing or Spots.LeadingPlayerSaruman
            local name = shadow == "Red" and --[[ui:turn.witchKing]]"The Witch-king" or --[[ui:turn.saruman]]"Saruman"
            getObjectFromGUID(IDs.ShadowLeaderToken).setPositionSmooth(spot, false, false)
            printToAll(--[[text:turn.leaderShadow]]name .. " Player (" .. seatCaption(shadow) .. ") has the Shadow Leading Player Token."--[[/text]], Player[shadow].color)
        end

        --look for missing decks
        IDs.FreePeoplesCharacterEventDeck =
            CheckDeck(
                {
                    id = IDs.FreePeoplesCharacterEventDeck,
                    position = Spots.FreePeoplesCharacterEventDeck,
                    name = --[[ui:turn.deckFreePeoplesCharacterEventDeck]]"Free Peoples Character Event Deck",
                    description = "Deck;Event;Character;FreePeoples;"
                }
            )
        IDs.ShadowCharacterEventDeck =
            CheckDeck(
                {
                    id = IDs.ShadowCharacterEventDeck,
                    position = Spots.ShadowCharacterEventDeck,
                    name = --[[ui:turn.deckShadowCharacterEventDeck]]"Shadow Character Event Deck",
                    description = "Deck;Event;Character;Shadow;"
                }
            )
        IDs.FreePeoplesStrategyEventDeck =
            CheckDeck(
                {
                    id = IDs.FreePeoplesStrategyEventDeck,
                    position = Spots.FreePeoplesStrategyEventDeck,
                    name = --[[ui:turn.deckFreePeoplesStrategyEventDeck]]"Free Peoples Strategy Event Deck",
                    description = "Deck;Event;Strategy;FreePeoples;"
                }
            )
        IDs.ShadowStrategyEventDeck =
            CheckDeck(
                {
                    id = IDs.ShadowStrategyEventDeck,
                    position = Spots.ShadowStrategyEventDeck,
                    name = --[[ui:turn.deckShadowStrategyEventDeck]]"Shadow Strategy Event Deck",
                    description = "Deck;Event;Strategy;Shadow;"
                }
            )
        if WarriorsOfMiddleEarth then
            IDs.WoME.FreePeoplesFactionDeck =
                CheckDeck(
                    {
                        id = IDs.WoME.FreePeoplesFactionDeck,
                        position = Spots.FreePeoplesFactionDeck,
                        name = --[[ui:turn.deckFreePeoplesFactionDeck]]"Free Peoples Faction Deck",
                        description = "Deck;Faction;FreePeoples;WoME;"
                    }
                )
            IDs.WoME.ShadowFactionDeck =
                CheckDeck(
                    {
                        id = IDs.WoME.ShadowFactionDeck,
                        position = Spots.ShadowFactionDeck,
                        name = --[[ui:turn.deckShadowFactionDeck]]"Shadow Faction Deck",
                        description = "Deck;Faction;Shadow;WoME;"
                    }
                )
        end

        --look for missing dice
        --
        --detect fellowship guide
        Global.call("DetectGuide")
        guideID = Global.getVar("Guide")
        NextStep = StepType.Phase1
        Step = StepType.Empty
    end
end

local function dealEventCards(player, characters, total)
    local ids = Global.call("GetIDs")
    local freePeoples = player == "Blue" or player == "Green"
    if characters > 0 then
        DrawFromDeck({
            player = player, count = characters, deckname = "Character Event",
            deckid = freePeoples and ids.FreePeoplesCharacterEventDeck or ids.ShadowCharacterEventDeck,
            deckspot = freePeoples and Spots.FreePeoplesCharacterEventDeck or Spots.ShadowCharacterEventDeck
        })
    end
    if characters < total then
        DrawFromDeck({
            player = player, count = total - characters, deckname = "Strategy Event",
            deckid = freePeoples and ids.FreePeoplesStrategyEventDeck or ids.ShadowStrategyEventDeck,
            deckspot = freePeoples and Spots.FreePeoplesStrategyEventDeck or Spots.ShadowStrategyEventDeck
        })
    end
end

-- Recover Action Dice and Draw Event Cards
function Phase1_Step()
    local IDs = Global.call("GetIDs")

    Phase = 1
    Global.setVar("Phase", Phase)
    printToAll(--[[ui:turn.phaseOneChat]]"Phase 1) Recover Action Dice and Draw Event Cards.")

    --display info on panel
    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.phaseOne]]"Phase 1) Recover Action Dice\nand Draw Event Cards",
            position = { 0, 0.1, -1.3 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "PerformPhase1",
            function_owner = self,
            label = --[[ui:turn.performOne]]"Perform Phase 1:\nRecover Action Dice and\nDraw Event Cards.",
            position = { 0, 0.1, 0 },
            width = 1600,
            height = 400,
            color = Colors.White,
            font_size = 100,
            tooltip = --[[ui:turn.performOneHint]]"Have the script perform all Phase 1 steps for you."
        }
    )
    self.createButton(
        {
            click_function = "Continue",
            function_owner = self,
            label = --[[ui:setup.next]]"Continue",
            position = { 0, 0.1, 1 },
            width = 1600,
            height = 200,
            color = { 1, 1, 1.2 },
            font_size = 100,
            tooltip = --[[ui:turn.finishOne]]"Click Continue after all Phase 1 steps are completed."
        }
    )

    function Continue()
        NextStep = StepType.Phase2
        Step = StepType.Empty
    end

    function PerformPhase1()
        self.clearButtons()
        --gather action dice
        startLuaCoroutine(self, "GatherActionDiceCoroutine")
        NextStep = StepType.Phase2
        local fp, shadow = leadingPlayers()
        local opening = tonumber(Turn) == 1
        local botfOpening = opening and TheBreakingOfTheFellowship
        local fpTeam = VersusMode == VersusType.TwoVersusTwo
        local shadowTeam = VersusMode ~= VersusType.OneVersusOne

        local function drawSide(first, partner, leader, factionDeck, factionSpot)
            -- BotF replaces only the opening events. WoME still goes to the leader.
            if not botfOpening and (opening or not partner) then
                dealEventCards(first, 1, 2)
            end
            if WarriorsOfMiddleEarth then
                DrawFromDeck({ deckname = "Faction", count = 1, player = leader,
                    deckid = factionDeck, deckspot = factionSpot })
            end
            if opening and partner and not botfOpening then
                dealEventCards(partner, 1, 2)
            end
        end

        drawSide("Blue", fpTeam and "Green", fp, IDs.WoME.FreePeoplesFactionDeck, Spots.FreePeoplesFactionDeck)
        drawSide("Red", shadowTeam and "Yellow", shadow, IDs.WoME.ShadowFactionDeck, Spots.ShadowFactionDeck)

        if botfOpening then
            NextStep = fpTeam and StepType.Phase1_BotF_GondorDrawMenu or StepType.Phase1_BotF_FreePeoplesDrawMenu
        elseif not opening and shadowTeam then
            NextStep = fpTeam and StepType.Phase1_GondorDrawMenu or StepType.Phase1_TheWitchKingDrawMenu
        end
        Step = StepType.Empty
    end
end

-- The Breaking of the Fellowship

-- BotF p. 9: neither teammate can inspect a hand before both have chosen.
local function chooseBotFHand(player, characters, total)
    if Step == StepType.Empty then return end
    self.clearButtons()
    if Step == StepType.Phase1_BotF_GondorDrawMenu or Step == StepType.Phase1_BotF_TheWitchKingDrawMenu then
        pendingBotFCharacters = characters
    else
        if pendingBotFCharacters then
            local partner = player == "Green" and "Blue" or "Red"
            dealEventCards(partner, pendingBotFCharacters, total)
            pendingBotFCharacters = nil
        end
        dealEventCards(player, characters, total)
    end
    Step = StepType.Empty
end

local function saveBotFChoice()
    -- Legacy saves already dealt the first hand. Never deal it again.
    if pendingBotFCharacters then
        self.setDescription(self.getDescription() .. "BotFCharacters:" .. pendingBotFCharacters .. ";")
    end
end

function Phase1_BotF_FP_DrawMenu()

    -- Free Peoples
    MoveGamePanel("FreePeoples")
    --choose which card combination to draw
    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.freeDraw]]"Free Peoples Player\nDraw Starting Event Cards:",
            position = { 0, 0.1, -1.2 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.freeWait]]"Free Peoples Player\nis choosing which\nEvent Cards to Draw",
            position = { 0, -0.1, -0 },
            rotation = { 180, 180, 0 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 0.5, 0.5, 1 }
        }
    )
    self.createButton(
        {
            click_function = "DrawC1S3",
            function_owner = self,
            label = --[[ui:turn.draw13]]"Draw: 1 Character + 3 Strategy",
            position = { 0, 0.1, -0.6 },
            width = 1600,
            height = 150,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            tooltip = --[[ui:turn.draw13Hint]]"Draw 1 Character Event Card and 3 Strategy Event Cards."
        }
    )
    self.createButton(
        {
            click_function = "DrawC2S2",
            function_owner = self,
            label = --[[ui:turn.draw22]]"Draw: 2 Character + 2 Strategy",
            position = { 0, 0.1, -0.3 },
            width = 1600,
            height = 150,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            tooltip = --[[ui:turn.draw22Hint]]"Draw 2 Character Event Cards and 2 Strategy Event Cards."
        }
    )
    self.createButton(
        {
            click_function = "DrawC3S1",
            function_owner = self,
            label = --[[ui:turn.draw31]]"Draw: 3 Character + 1 Strategy",
            position = { 0, 0.1, 0 },
            width = 1600,
            height = 150,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            tooltip = --[[ui:turn.draw31Hint]]"Draw 3 Character Event Cards and 1 Strategy Event Card."
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label =
            --[[ui:turn.freeSolo]]"The Breaking of the Fellowship (Turn 1 Only)\nThe Free Peoples player draws four Event Cards.\nAll cards must be drawn before looking at them.\nAt least 1 card from each deck must be drawn.",
            position = { 0, 0.1, 1 },
            width = 0,
            height = 0,
            font_size = 50,
            font_color = { 1, 1, 0 }
        }
    )
    if VersusMode == VersusType.OneVersusOne then
        NextStep = StepType.Phase1_BotF_ShadowDrawMenu
    else
        NextStep = StepType.Phase1_BotF_TheWitchKingDrawMenu
    end

    function DrawC1S3()
        chooseBotFHand("Blue", 1, 4)
    end

    function DrawC2S2()
        chooseBotFHand("Blue", 2, 4)
    end

    function DrawC3S1()
        chooseBotFHand("Blue", 3, 4)
    end
end

-- The Breaking of the Fellowship
function Phase1_BotF_SH_DrawMenu()

    MoveGamePanel("Shadow")
    --choose which card combination to draw
    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.shadowDraw]]"Shadow Player\nDraw Starting Event Cards:",
            position = { 0, 0.1, -1.2 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 0, 0 }
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.shadowWait]]"Shadow Player\nis choosing which\nEvent Cards to Draw",
            position = { 0, -0.1, 0 },
            rotation = { 180, 180, 0 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 1, 0.5, 0.5 }
        }
    )
    self.createButton(
        {
            click_function = "DrawC1S5",
            function_owner = self,
            label = --[[ui:turn.draw15]]"Draw: 1 Character + 5 Strategy",
            position = { 0, 0.1, -0.6 },
            width = 1600,
            height = 150,
            color = { 1, 0.5, 0.5 },
            font_size = 75,
            tooltip = --[[ui:turn.draw15Hint]]"Draw 1 Character Event Card and 5 Strategy Event Cards."
        }
    )
    self.createButton(
        {
            click_function = "DrawC2S4",
            function_owner = self,
            label = --[[ui:turn.draw24]]"Draw: 2 Character + 4 Strategy",
            position = { 0, 0.1, -0.3 },
            width = 1600,
            height = 150,
            color = { 1, 0.5, 0.5 },
            font_size = 75,
            tooltip = --[[ui:turn.draw24Hint]]"Draw 2 Character Event Cards and 4 Strategy Event Cards."
        }
    )
    self.createButton(
        {
            click_function = "DrawC3S3",
            function_owner = self,
            label = --[[ui:turn.draw33]]"Draw: 3 Character + 3 Strategy",
            position = { 0, 0.1, 0 },
            width = 1600,
            height = 150,
            color = { 1, 0.5, 0.5 },
            font_size = 75,
            tooltip = --[[ui:turn.draw33Hint]]"Draw 3 Character Event Cards and 3 Strategy Event Cards."
        }
    )
    self.createButton(
        {
            click_function = "DrawC4S2",
            function_owner = self,
            label = --[[ui:turn.draw42]]"Draw: 4 Character + 2 Strategy",
            position = { 0, 0.1, 0.3 },
            width = 1600,
            height = 150,
            color = { 1, 0.5, 0.5 },
            font_size = 75,
            tooltip = --[[ui:turn.draw42Hint]]"Draw 4 Character Event Cards and 2 Strategy Event Cards."
        }
    )
    self.createButton(
        {
            click_function = "DrawC5S1",
            function_owner = self,
            label = --[[ui:turn.draw51]]"Draw: 5 Character + 1 Strategy",
            position = { 0, 0.1, 0.6 },
            width = 1600,
            height = 150,
            color = { 1, 0.5, 0.5 },
            font_size = 75,
            tooltip = --[[ui:turn.draw51Hint]]"Draw 5 Character Event Cards and 1 Strategy Event Card."
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label =
            --[[ui:turn.shadowSolo]]"The Breaking of the Fellowship (Turn 1 Only)\nThe Shadow player draws six Event Cards.\nAll cards must be drawn before looking at them.\nAt least 1 card from each deck must be drawn.",
            position = { 0, 0.1, 1 },
            width = 0,
            height = 0,
            font_size = 50,
            font_color = { 1, 1, 0 }
        }
    )

    NextStep = StepType.Phase2
    function DrawC1S5()
        chooseBotFHand("Red", 1, 6)
    end

    function DrawC2S4()
        chooseBotFHand("Red", 2, 6)
    end

    function DrawC3S3()
        chooseBotFHand("Red", 3, 6)
    end

    function DrawC4S2()
        chooseBotFHand("Red", 4, 6)
    end

    function DrawC5S1()
        chooseBotFHand("Red", 5, 6)
    end
end

function Phase1_BotF_GondorPlayer_DrawMenu()
    pendingBotFCharacters = nil
    --move game panel to player's spot
    MoveGamePanel("Gondor")
    --choose which card combination to draw
    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.blueDraw]]"Free Peoples: Gondor (Blue) Player\nDraw Starting Event Cards:",
            position = { 0, 0.1, -1.2 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.blueWait]]"Free Peoples\nGondor (Blue) Player\nis choosing which\nEvent Cards to Draw",
            position = { 0, -0.1, -0 },
            rotation = { 180, 180, 0 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 0.5, 0.5, 1 }
        }
    )
    self.createButton(
        {
            click_function = "DrawC2S0",
            function_owner = self,
            label = --[[ui:turn.draw20]]"Draw: 2 Character",
            position = { 0, 0.1, -0.6 },
            width = 1600,
            height = 150,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            tooltip = --[[ui:turn.draw20Hint]]"Draw 2 Character Event Cards and 0 Strategy Event Cards."
        }
    )
    self.createButton(
        {
            click_function = "DrawC1S1",
            function_owner = self,
            label = --[[ui:turn.draw11]]"Draw: 1 Character + 1 Strategy",
            position = { 0, 0.1, -0.3 },
            width = 1600,
            height = 150,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            tooltip = --[[ui:turn.draw11Hint]]"Draw 1 Character Event Card and 1 Strategy Event Card."
        }
    )
    self.createButton(
        {
            click_function = "DrawC0S2",
            function_owner = self,
            label = --[[ui:turn.draw02]]"Draw: 2 Strategy",
            position = { 0, 0.1, 0 },
            width = 1600,
            height = 150,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            tooltip = --[[ui:turn.draw02Hint]]"Draw 2 Strategy Event Cards and 0 Character Event Cards."
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label =
            --[[ui:turn.freePair]]"The Breaking of the Fellowship (Turn 1 Only)\nThe Free Peoples players draw two Event Cards each.\nAll cards must be drawn before looking at them.\nAt least 1 card out of the 4 total from each deck.",
            position = { 0, 0.1, 1 },
            width = 0,
            height = 0,
            font_size = 50,
            font_color = { 1, 1, 0 }
        }
    )
    NextStep = StepType.Phase1_BotF_RohanDrawMenu
    function DrawC2S0()
        chooseBotFHand("Blue", 2, 2)
    end

    function DrawC1S1()
        chooseBotFHand("Blue", 1, 2)
    end

    function DrawC0S2()
        chooseBotFHand("Blue", 0, 2)
    end
end

function Phase1_BotF_RohanPlayer_DrawMenu()
    saveBotFChoice()
    MoveGamePanel("Rohan")

    --choose which card combination to draw
    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.greenDraw]]"Free Peoples: Rohan (Green) Player\nDraw Starting Event Cards:",
            position = { 0, 0.1, -1.2 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.greenWait]]"Free Peoples\nRohan (Green) Player\nis choosing which\nEvent Cards to Draw",
            position = { 0, -0.1, -0 },
            rotation = { 180, 180, 0 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 0.5, 1, 0.5 }
        }
    )
    if pendingBotFCharacters and pendingBotFCharacters < 2 then
        self.createButton(
            {
                click_function = "DrawC2S0",
                function_owner = self,
                label = --[[ui:turn.draw20]]"Draw: 2 Character",
                position = { 0, 0.1, -0.6 },
                width = 1600,
                height = 150,
                color = { 0.7, 0.7, 1 },
                font_size = 75,
                tooltip = --[[ui:turn.draw20HintRohan]]"Draw 2 Character Event Card and 0 Strategy Event Cards."
            }
        )
    end

    self.createButton(
        {
            click_function = "DrawC1S1",
            function_owner = self,
            label = --[[ui:turn.draw11]]"Draw: 1 Character + 1 Strategy",
            position = { 0, 0.1, -0.3 },
            width = 1600,
            height = 150,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            tooltip = --[[ui:turn.draw11Hint]]"Draw 1 Character Event Card and 1 Strategy Event Card."
        }
    )
    if pendingBotFCharacters and pendingBotFCharacters > 0 then
        self.createButton(
            {
                click_function = "DrawC0S2",
                function_owner = self,
                label = --[[ui:turn.draw02]]"Draw: 2 Strategy",
                position = { 0, 0.1, 0 },
                width = 1600,
                height = 150,
                color = { 0.7, 0.7, 1 },
                font_size = 75,
                tooltip = --[[ui:turn.draw02Hint]]"Draw 2 Strategy Event Cards and 0 Character Event Cards."
            }
        )
    end

    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label =
            --[[ui:turn.freePair]]"The Breaking of the Fellowship (Turn 1 Only)\nThe Free Peoples players draw two Event Cards each.\nAll cards must be drawn before looking at them.\nAt least 1 card out of the 4 total from each deck.",
            position = { 0, 0.1, 1 },
            width = 0,
            height = 0,
            font_size = 50,
            font_color = { 1, 1, 0 }
        }
    )
    NextStep = StepType.Phase1_BotF_TheWitchKingDrawMenu
    function DrawC2S0()
        chooseBotFHand("Green", 2, 2)
    end

    function DrawC1S1()
        chooseBotFHand("Green", 1, 2)
    end

    function DrawC0S2()
        chooseBotFHand("Green", 0, 2)
    end
end

function Phase1_BotF_TheWitchKingPlayer_DrawMenu()
    pendingBotFCharacters = nil
    --move game panel to player's spot
    MoveGamePanel("TheWitchKing")
    --choose which card combination to draw
    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.redDraw]]"Shadow: The Witch-King (Red) Player\nDraw Starting Event Cards:",
            position = { 0, 0.1, -1.2 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.redWait]]"Shadow\nThe Witch-King (Red) Player\nis choosing which\nEvent Cards to Draw",
            position = { 0, -0.1, -0 },
            rotation = { 180, 180, 0 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 1, 0.5, 0.5 }
        }
    )
    self.createButton(
        {
            click_function = "DrawC3S0",
            function_owner = self,
            label = --[[ui:turn.draw30]]"Draw: 3 Character",
            position = { 0, 0.1, -0.6 },
            width = 1600,
            height = 150,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            tooltip = --[[ui:turn.draw30Hint]]"Draw 3 Character Event Cards and 0 Strategy Event Cards."
        }
    )
    self.createButton(
        {
            click_function = "DrawC2S1",
            function_owner = self,
            label = --[[ui:turn.draw21]]"Draw: 2 Character + 1 Strategy",
            position = { 0, 0.1, -0.3 },
            width = 1600,
            height = 150,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            tooltip = --[[ui:turn.draw21Hint]]"Draw 2 Character Event Cards and 1 Strategy Event Card."
        }
    )
    self.createButton(
        {
            click_function = "DrawC1S2",
            function_owner = self,
            label = --[[ui:turn.draw12]]"Draw: 1 Character + 2 Strategy",
            position = { 0, 0.1, 0 },
            width = 1600,
            height = 150,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            tooltip = --[[ui:turn.draw12Hint]]"Draw 1 Character Event Card and 2 Strategy Event Cards."
        }
    )
    self.createButton(
        {
            click_function = "DrawC0S3",
            function_owner = self,
            label = --[[ui:turn.draw03]]"Draw: 3 Strategy",
            position = { 0, 0.1, 0.3 },
            width = 1600,
            height = 150,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            tooltip = --[[ui:turn.draw03Hint]]"Draw 3 Strategy Event Cards and 0 Character Event Cards."
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label =
            --[[ui:turn.shadowPair]]"The Breaking of the Fellowship (Turn 1 Only)\nThe Shadow players draw three Event Cards each.\nAll cards must be drawn before looking at them.\nAt least 1 card out of the 6 total from each deck.",
            position = { 0, 0.1, 1 },
            width = 0,
            height = 0,
            font_size = 50,
            font_color = { 1, 1, 0 }
        }
    )
    NextStep = StepType.Phase1_BotF_SarumanDrawMenu
    function DrawC3S0()
        chooseBotFHand("Red", 3, 3)
    end

    function DrawC2S1()
        chooseBotFHand("Red", 2, 3)
    end

    function DrawC1S2()
        chooseBotFHand("Red", 1, 3)
    end

    function DrawC0S3()
        chooseBotFHand("Red", 0, 3)
    end
end

function Phase1_BotF_SarumanPlayer_DrawMenu()
    saveBotFChoice()
    MoveGamePanel("Saruman")

    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.yellowDraw]]"Shadow: Saruman (Yellow) Player\nDraw Starting Event Cards:",
            position = { 0, 0.1, -1.2 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.yellowWait]]"Shadow\nSaruman (Yellow) Player\nis choosing which\nEvent Cards to Draw",
            position = { 0, -0.1, -0 },
            rotation = { 180, 180, 0 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 1, 1, 0 }
        }
    )
    if pendingBotFCharacters and pendingBotFCharacters < 3 then
        self.createButton(
            {
                click_function = "DrawC3S0",
                function_owner = self,
                label = --[[ui:turn.draw30]]"Draw: 3 Character",
                position = { 0, 0.1, -0.6 },
                width = 1600,
                height = 150,
                color = { 0.7, 0.7, 1 },
                font_size = 75,
                tooltip = --[[ui:turn.draw30Hint]]"Draw 3 Character Event Cards and 0 Strategy Event Cards."
            }
        )
    end

    self.createButton(
        {
            click_function = "DrawC2S1",
            function_owner = self,
            label = --[[ui:turn.draw21]]"Draw: 2 Character + 1 Strategy",
            position = { 0, 0.1, -0.3 },
            width = 1600,
            height = 150,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            tooltip = --[[ui:turn.draw21Hint]]"Draw 2 Character Event Cards and 1 Strategy Event Card."
        }
    )
    self.createButton(
        {
            click_function = "DrawC1S2",
            function_owner = self,
            label = --[[ui:turn.draw12]]"Draw: 1 Character + 2 Strategy",
            position = { 0, 0.1, 0 },
            width = 1600,
            height = 150,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            tooltip = --[[ui:turn.draw12Hint]]"Draw 1 Character Event Card and 2 Strategy Event Cards."
        }
    )
    if pendingBotFCharacters and pendingBotFCharacters > 0 then
        self.createButton(
            {
                click_function = "DrawC0S3",
                function_owner = self,
                label = --[[ui:turn.draw03]]"Draw: 3 Strategy",
                position = { 0, 0.1, 0.3 },
                width = 1600,
                height = 150,
                color = { 0.7, 0.7, 1 },
                font_size = 75,
                tooltip = --[[ui:turn.draw03Hint]]"Draw 3 Strategy Event Cards and 0 Character Event Cards."
            }
        )
    end

    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label =
            --[[ui:turn.shadowPair]]"The Breaking of the Fellowship (Turn 1 Only)\nThe Shadow players draw three Event Cards each.\nAll cards must be drawn before looking at them.\nAt least 1 card out of the 6 total from each deck.",
            position = { 0, 0.1, 1 },
            width = 0,
            height = 0,
            font_size = 50,
            font_color = { 1, 1, 0 }
        }
    )
    NextStep = StepType.Phase2
    function DrawC3S0()
        chooseBotFHand("Yellow", 3, 3)
    end

    function DrawC2S1()
        chooseBotFHand("Yellow", 2, 3)
    end

    function DrawC1S2()
        chooseBotFHand("Yellow", 1, 3)
    end

    function DrawC0S3()
        chooseBotFHand("Yellow", 0, 3)
    end
end

function Phase1_GondorPlayer_DrawMenu()
    local IDs = Global.call("GetIDs")
    MoveGamePanel("Gondor")

    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.gondorDraw]]"Free Peoples: Gondor (Blue) Player\nChoose which type of Event Card to draw:",
            position = { 0, 0.1, -1.2 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 0.5, 0.5, 1 }
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.gondorWait]]"The Free Peoples\nGondor (Blue) Player\nis deciding which type\nof event card to draw",
            position = { 0, -0.1, 0 },
            rotation = { 180, 180, 0 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 0.5, 0.5, 1 }
        }
    )
    self.createButton(
        {
            click_function = "DrawCharacter",
            function_owner = self,
            label = --[[ui:turn.character]]"Draw\nCharacter\nEvent\nCard",
            position = { -0.75, 0.1, 0 },
            rotation = { 0, 0, 0 },
            width = 500,
            height = 900,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "DrawStrategy",
            function_owner = self,
            label = --[[ui:turn.strategy]]"Draw\nStrategy\nEvent\nCard",
            position = { 0.75, 0.1, 0 },
            rotation = { 0, 0, 0 },
            width = 500,
            height = 900,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            font_color = { 1, 1, 1 }
        }
    )
    function DrawCharacter()
        self.clearButtons()
        DrawFromDeck(
            {
                deckname = "Character Event",
                deckid = IDs.FreePeoplesCharacterEventDeck,
                deckspot = Spots.FreePeoplesCharacterEventDeck,
                count = 1,
                player = "Blue"
            }
        )
        NextStep = StepType.Phase1_RohanDrawMenu
        Step = StepType.Empty
    end

    function DrawStrategy()
        self.clearButtons()
        DrawFromDeck(
            {
                deckname = "Strategy Event",
                deckid = IDs.FreePeoplesStrategyEventDeck,
                deckspot = Spots.FreePeoplesStrategyEventDeck,
                count = 1,
                player = "Blue"
            }
        )
        NextStep = StepType.Phase1_RohanDrawMenu
        Step = StepType.Empty
    end
end

function Phase1_RohanPlayer_DrawMenu()
    local IDs = Global.call("GetIDs")
    MoveGamePanel("Rohan")

    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.rohanDraw]]"Free Peoples: Rohan (Green) Player\nChoose which type of Event Card to draw:",
            position = { 0, 0.1, -1.2 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 0, 1, 0 }
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.rohanWait]]"The Free Peoples\nRohan (Green) Player\nis deciding which type\nof event card to draw",
            position = { 0, -0.1, 0 },
            rotation = { 180, 180, 0 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 0, 1, 0 }
        }
    )
    self.createButton(
        {
            click_function = "DrawCharacter",
            function_owner = self,
            label = --[[ui:turn.character]]"Draw\nCharacter\nEvent\nCard",
            position = { -0.75, 0.1, 0 },
            rotation = { 0, 0, 0 },
            width = 500,
            height = 900,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "DrawStrategy",
            function_owner = self,
            label = --[[ui:turn.strategy]]"Draw\nStrategy\nEvent\nCard",
            position = { 0.75, 0.1, 0 },
            rotation = { 0, 0, 0 },
            width = 500,
            height = 900,
            color = { 0.7, 0.7, 1 },
            font_size = 75,
            font_color = { 1, 1, 1 }
        }
    )
    function DrawCharacter()
        self.clearButtons()
        DrawFromDeck(
            {
                deckname = "Character Event",
                deckid = IDs.FreePeoplesCharacterEventDeck,
                count = 1,
                player =
                "Green"
            }
        )
        NextStep = StepType.Phase1_TheWitchKingDrawMenu
        Step = StepType.Empty
    end

    function DrawStrategy()
        self.clearButtons()
        DrawFromDeck(
            {
                deckname = "Strategy Event",
                deckid = IDs.FreePeoplesStrategyEventDeck,
                deckspot = Spots.FreePeoplesStrategyEventDeck,
                count = 1,
                player = "Green"
            }
        )
        NextStep = StepType.Phase1_TheWitchKingDrawMenu
        Step = StepType.Empty
    end
end

function Phase1_TheWitchKingPlayer_DrawMenu()
    local IDs = Global.call("GetIDs")
    MoveGamePanel("TheWitchKing")

    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.witchDraw]]"Shadow: The Witch-king (Red) Player\nChoose which type of Event Card to draw:",
            position = { 0, 0.1, -1.2 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 0, 0 }
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.witchWait]]"Shadow\nThe Witch-king (Red) Player\nis deciding which type\nof event card to draw",
            position = { 0, -0.1, 0 },
            rotation = { 180, 180, 0 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 1, 0, 0 }
        }
    )
    self.createButton(
        {
            click_function = "DrawCharacter",
            function_owner = self,
            label = --[[ui:turn.character]]"Draw\nCharacter\nEvent\nCard",
            position = { -0.75, 0.1, 0 },
            rotation = { 0, 0, 0 },
            width = 500,
            height = 900,
            color = { 1, 0.5, 0.5 },
            font_size = 75,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "DrawStrategy",
            function_owner = self,
            label = --[[ui:turn.strategy]]"Draw\nStrategy\nEvent\nCard",
            position = { 0.75, 0.1, 0 },
            rotation = { 0, 0, 0 },
            width = 500,
            height = 900,
            color = { 1, 0.5, 0.5 },
            font_size = 75,
            font_color = { 1, 1, 1 }
        }
    )
    function DrawCharacter()
        self.clearButtons()
        DrawFromDeck(
            {
                deckname = "Character Event",
                deckid = IDs.ShadowCharacterEventDeck,
                deckspot = Spots.ShadowCharacterEventDeck,
                count = 1,
                player = "Red"
            }
        )
        NextStep = StepType.Phase1_SarumanDrawMenu
        Step = StepType.Empty
    end

    function DrawStrategy()
        self.clearButtons()
        DrawFromDeck(
            {
                deckname = "Strategy Event",
                deckid = IDs.ShadowStrategyEventDeck,
                deckspot = Spots.ShadowStrategyEventDeck,
                count = 1,
                player = "Red"
            }
        )
        NextStep = StepType.Phase1_SarumanDrawMenu
        Step = StepType.Empty
    end
end

function Phase1_SarumanPlayer_DrawMenu()
    local IDs = Global.call("GetIDs")
    MoveGamePanel("Saruman")

    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.wizardDraw]]"Shadow: Saruman (Yellow) Player\nChoose which type of Event Card to draw:",
            position = { 0, 0.1, -1.2 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 1, 0 }
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.wizardWait]]"Shadow\nSaruman (Yellow) Player\nis deciding which type\nof event card to draw",
            position = { 0, -0.1, 0 },
            rotation = { 180, 180, 0 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 1, 1, 0 }
        }
    )
    self.createButton(
        {
            click_function = "DrawCharacter",
            function_owner = self,
            label = --[[ui:turn.character]]"Draw\nCharacter\nEvent\nCard",
            position = { -0.75, 0.1, 0 },
            rotation = { 0, 0, 0 },
            width = 500,
            height = 900,
            color = { 1, 0.5, 0.5 },
            font_size = 75,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "DrawStrategy",
            function_owner = self,
            label = --[[ui:turn.strategy]]"Draw\nStrategy\nEvent\nCard",
            position = { 0.75, 0.1, 0 },
            rotation = { 0, 0, 0 },
            width = 500,
            height = 900,
            color = { 1, 0.5, 0.5 },
            font_size = 75,
            font_color = { 1, 1, 1 }
        }
    )
    function DrawCharacter()
        self.clearButtons()
        DrawFromDeck(
            {
                deckname = "Character Event",
                deckid = IDs.ShadowCharacterEventDeck,
                deckspot = Spots.ShadowCharacterEventDeck,
                count = 1,
                player = "Yellow"
            }
        )
        NextStep = StepType.Phase2
        Step = StepType.Empty
    end

    function DrawStrategy()
        self.clearButtons()
        DrawFromDeck(
            {
                deckname = "Strategy Event",
                deckid = IDs.ShadowStrategyEventDeck,
                deckspot = Spots.ShadowStrategyEventDeck,
                count = 1,
                player = "Yellow"
            }
        )
        NextStep = StepType.Phase2
        Step = StepType.Empty
    end
end

function Phase2_FellowshipStep()
    local IDs = Global.call("GetIDs")
    Phase = 2
    Global.setVar("Phase", Phase)
    Global.call("RefreshHandLimits")
    printToAll(--[[ui:turn.phaseTwoChat]]"Phase 2) Fellowship Phase.")
    Global.call("FellowshipMenu")

    MoveGamePanel("All")

    -- display info on panel
    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.phaseTwo]]"Phase 2) Fellowship Phase",
            position = { 0, 0.1, -1.4 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 1, 1 }
        }
    )
    local Phase2Text =
    --[[ui:turn.fellowship]]"Free Peoples may now:\n\nDeclare the position of the Fellowship.\nChange the Guide of the Fellowship."
    if TheBreakingOfTheFellowship then
        Phase2Text =
        --[[ui:turn.broken]]"Free Peoples may now:\n\nDeclare the position of the Fellowship.\n\n(The Fellowship is Broken, Gollum is the Guide)."
    elseif Turn == 1 and LordsOfMiddleEarth then
        local gimliStart = TheFateOfErebor and --[[ui:turn.hills]]"Iron Hills or Ered Luin" or --[[ui:turn.erebor]]"Erebor"
        Phase2Text = Phase2Text ..
            --[[text:turn.council]]"\n\nThis turn only (Turn 1), Free Peoples may (if eligible):\n\nDeclare Meriadoc outside the Fellowship (The Shire).\n  Declare Peregrin outside the Fellowship (The Shire).\n  Declare Boromir outside the Fellowship (Minas Tirith).\n  Gimli: Dwarven Lord may start in " .. gimliStart .. ".\n  Declare Legolas outside the Fellowship (Woodland Realm)."--[[/text]]
    end

    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = Phase2Text,
            position = { 0, 0.1, -0.1 },
            width = 0,
            height = 0,
            font_size = 75,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "Continue",
            function_owner = self,
            label = --[[ui:setup.next]]"Continue",
            position = { 0, 0.1, 1.2 },
            width = 1600,
            height = 200,
            color = { 1, 1, 1.2 },
            font_size = 100,
            tooltip = --[[ui:turn.finishTwo]]"Click Continue when Phase 2 steps are complete."
        }
    )
    function Continue()
        NextStep = StepType.Phase3
        --Turn 1 with LoME?
        if Turn == 1 and LordsOfMiddleEarth then
            if getObjectFromGUID(IDs.LoME.ShadowToken1) == nil or getObjectFromGUID(IDs.LoME.ShadowToken2) == nil then
                printToAll(--[[ui:turn.missingTokens]]"UHOH! Couldn't find the Shadow Tokens!\nNo Shadow Tokens could be assigned.")
                Step = StepType.Empty
            elseif TheBreakingOfTheFellowship then
                printToAll(
                    --[[ui:turn.skipTokens]]"Shadow Tokens from Lords of Middle-Earth are not used in the Breaking of the Fellowship scenario."
                )
                Step = StepType.Empty
            else --look for seperated companions
                FellowshipCount = 8 --start with 8 in the fellowship.
                local TokenCount = 0
                if not InFellowship({ Role = "Meriadoc" }) then
                    TokenCount = TokenCount + 1
                    FellowshipCount = FellowshipCount - 1
                end

                if not InFellowship({ Role = "Peregrin" }) then
                    TokenCount = TokenCount + 1
                    FellowshipCount = FellowshipCount - 1
                end

                if not InFellowship({ Role = "Boromir" }) then
                    TokenCount = TokenCount + 1
                    FellowshipCount = FellowshipCount - 1
                end

                if not InFellowship({ Role = "Gimli" }) then
                    TokenCount = TokenCount + 1
                    FellowshipCount = FellowshipCount - 1
                end

                if not InFellowship({ Role = "Legolas" }) then
                    TokenCount = TokenCount + 1
                    FellowshipCount = FellowshipCount - 1
                end

                printToAll(--[[text:turn.outside]]TokenCount .. " Companions were found outside the Fellowship Box."--[[/text]])
                if TokenCount == 0 then
                    printToAll(
                        --[[ui:turn.noTokens]]"The Shadow receive no Shadow Tokens. (There were no Companions declared outside the Fellowship)."
                    )
                    getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID(IDs.LoME.ShadowToken1))
                    getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID(IDs.LoME.ShadowToken2))
                    Step = StepType.Empty
                elseif TokenCount == 1 then
                    printToAll(
                        --[[ui:turn.oneToken]]"The Shadow chooses 1 Shadow Token. (There was 1 Companion declared outside the Fellowship)."
                    )
                    MoveGamePanel("Shadow")
                    self.clearButtons()
                    self.createButton(
                        {
                            click_function = "Nothing",
                            function_owner = self,
                            label = --[[ui:turn.chooseToken]]"Shadow Player: Choose 1 Shadow Token:",
                            position = { 0, 0.1, -1.3 },
                            width = 0,
                            height = 0,
                            font_size = 100,
                            font_color = { 1, 1, 1 }
                        }
                    )
                    self.createButton(
                        {
                            click_function = "Nothing",
                            function_owner = self,
                            label = --[[ui:turn.tokenWait]]"Shadow is choosing\na Shadow Token",
                            position = { 0, -0.1, 0 },
                            rotation = { 180, 180, 0 },
                            width = 0,
                            height = 0,
                            font_size = 150,
                            font_color = { 1, 0.5, 0.5 }
                        }
                    )
                    self.createButton(
                        {
                            click_function = "ChooseShadowToken1",
                            function_owner = self,
                            label = --[[ui:turn.move]]"Move Nazgul and Minions (Shadow Token)",
                            position = { 0, 0.1, -0.3 },
                            width = 1500,
                            height = 250,
                            font_size = 75,
                            color = { 1, 0, 0 },
                            font_color = Colors.ButtonSelected,
                            tooltip = --[[ui:turn.moveHint]]"Choose the Shadow Token that can Move Nazgul and Minions."
                        }
                    )
                    self.createButton(
                        {
                            click_function = "ChooseShadowToken2",
                            function_owner = self,
                            label = --[[ui:turn.politics]]"Advance a Shadow Nation on the\nPolitical Track (Shadow Token)",
                            position = { 0, 0.1, 0.3 },
                            width = 1500,
                            height = 250,
                            font_size = 75,
                            color = { 1, 0, 0 },
                            font_color = Colors.ButtonSelected,
                            tooltip =
                            --[[ui:turn.politicsHint]]"Choose the Shadow Token that can Advance a Shadow Nation on the\nPolitical Track."
                        }
                    )
                    function ChooseShadowToken1()
                        self.clearButtons()
                        getObjectFromGUID(IDs.LoME.ShadowToken1).setPositionSmooth({ 12.5, 1.02, -29 }, false,
                            true)
                        getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID(IDs.LoME.ShadowToken2))
                        Step = StepType.Empty
                    end

                    function ChooseShadowToken2()
                        self.clearButtons()
                        getObjectFromGUID(IDs.LoME.ShadowToken2).setPositionSmooth({ 12.5, 1.02, -29 }, false,
                            true)
                        getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID(IDs.LoME.ShadowToken1))
                        Step = StepType.Empty
                    end
                else --shadow gets both tokens
                    printToAll(
                        --[[ui:turn.bothTokens]]"The Shadow receive both Shadow Tokens. (There were 2 or more Companions declared outside the Fellowship)."
                    )
                    getObjectFromGUID(IDs.LoME.ShadowToken1).setPositionSmooth({ 12.5, 1.02, -29 }, false, true)
                    getObjectFromGUID(IDs.LoME.ShadowToken2).setPositionSmooth({ 12.5, 1.02, -31 }, false, true)
                    Step = StepType.Empty
                end
            end
        else
            Step = StepType.Empty
        end
    end
end

-- The last two digits distinguish 11–14 from 1–4, including counts above 100.
local function countedText(count, one, few, many)
    if count == 1 then return one end
    if --[[locale]]"en" == "en" then return many end
    local last, pair = count % 10, count % 100
    if pair >= 11 and pair <= 14 then return many end
    if last == 1 then return one end
    if last >= 2 and last <= 4 then return few end
    return many
end

function Phase3_HuntAllocationStep()
    local IDs = Global.call("GetIDs")
    Phase = 3

    Global.setVar("Phase", Phase)
    printToAll(--[[ui:turn.phaseThree]]"Phase 3) Hunt Allocation.")

    MoveGamePanel("All")

    --display info on panel
    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.phaseThree]]"Phase 3) Hunt Allocation.",
            position = { 0, 0.1, -1.4 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 1, 1 }
        }
    )
    FellowshipCount = #GetFellowshipCompanions()
    local mustAllocate = recoveredMovementDice > 0
    local MinimumAllocation = mustAllocate and 1 or 0
    local MaximumAllocation = math.max(1, FellowshipCount)

    local Phase3Text =
        --[[text:turn.allocate]]"The Shadow may allocate Action Dice to the Hunt Box.\n(Minimum: " ..
        MinimumAllocation .. ", Maximum: " .. MaximumAllocation .. ")\n"--[[/text]]
    if mustAllocate then
        local movementDice = countedText(recoveredMovementDice, --[[ui:turn.oneDie]]"movement die",
            --[[ui:turn.fewDice]]"movement dice", --[[ui:turn.manyDice]]"movement dice")
        Phase3Text = Phase3Text .. --[[text:turn.recovered]]"The Free Peoples recovered " .. recoveredMovementDice .. " " .. movementDice .. " from the Hunt Box.\n"--[[/text]]
        Phase3Text = Phase3Text .. --[[ui:turn.mustAllocate]]"The Shadow must allocate at least one die.\n"
    end

    Phase3Text = Phase3Text .. --[[text:turn.companions]]"\nThere are " .. FellowshipCount .. " Companions in the Fellowship.\n"--[[/text]]
    if FellowshipCount < 1 then
        Phase3Text = Phase3Text .. --[[ui:turn.empty]]"The Shadow can always place at least 1 die in the Hunt Box."
    else
        Phase3Text =
            Phase3Text .. --[[text:turn.limit]]"The Shadow cannot allocate more than " .. FellowshipCount .. " in the Hunt Box."--[[/text]]
    end

    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = Phase3Text,
            position = { 0, 0.1, -0.1 },
            width = 0,
            height = 0,
            font_size = 75,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "Continue",
            function_owner = self,
            label = --[[ui:setup.next]]"Continue",
            position = { 0, 0.1, 1.2 },
            width = 1600,
            height = 200,
            color = { 1, 1, 1.2 },
            font_size = 100,
            tooltip = --[[ui:turn.finishThree]]"Click Continue when Phase 3 steps are complete."
        }
    )
    HuntBoxShadowDiceArray = {}
    HuntBoxFreePeoplesDiceArray = {}

    if mustAllocate then
        --allocate the first Shadow dice to the hunt box
        local shadowDiceId = IDs.ShadowActionDice[1]
        HuntBoxShadowDiceArray = { shadowDiceId }

        local shadowDice = getObjectFromGUID(shadowDiceId)
        shadowDice.setPositionSmooth(Spots.ShadowHuntBoxDice[1], false, false)
        shadowDice.setRotation({ 90, 0, 0 })
    end

    function Continue()
        NextStep = StepType.Phase4
        Step = StepType.Empty
    end
end

function Phase4_ActionRollStep()
    Phase = 4
    Global.setVar("Phase", Phase)
    printToAll(--[[ui:turn.phaseFour]]"Phase 4) Action Roll.")
    MoveGamePanel("All")
    --display info on panel
    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.phaseFour]]"Phase 4) Action Roll.",
            position = { 0, 0.1, -1.4 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "PerformPhase4",
            function_owner = self,
            label = --[[ui:turn.performFour]]"Perform Phase 4:\nRoll Action Dice.",
            position = { 0, 0.1, 0 },
            width = 1600,
            height = 400,
            color = Colors.White,
            font_size = 100,
            tooltip = --[[ui:turn.performFourHint]]"Click to roll all Action Dice in the Dice Boxes."
        }
    )
    self.createButton(
        {
            click_function = "Continue",
            function_owner = self,
            label = --[[ui:setup.next]]"Continue",
            position = { 0, 0.1, 1.2 },
            width = 1600,
            height = 200,
            color = Colors.White,
            font_size = 100
        }
    )
    function PerformPhase4()
        self.clearButtons()
        startLuaCoroutine(self, "RollActionDiceCoroutine")
        --auto advance to next step after 2 seconds
        NextStep = StepType.Phase5
        Wait.time(
            function ()
                Step = StepType.Empty
            end,
            2
        )
    end

    function Continue()
        NextStep = StepType.Phase5
        Step = StepType.Empty
    end
end

function Phase5_ActionResolutionStep()
    Phase = 5
    Global.setVar("Phase", Phase)
    printToAll(--[[ui:turn.phaseFive]]"Phase 5) Action Resolution.")
    MoveGamePanel("All")
    --display info on panel
    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.phaseFive]]"Phase 5) Action Resolution.",
            position = { 0, 0.1, 0 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "Continue",
            function_owner = self,
            label = --[[ui:setup.next]]"Continue",
            position = { 0, 0.1, 1.2 },
            width = 1600,
            height = 200,
            color = Colors.White,
            font_size = 100
        }
    )
    function Continue()
        NextStep = StepType.Phase6
        Step = StepType.Empty
    end
end

function Phase6_VictoryCheckStep()
    Phase = 6
    Global.setVar("Phase", Phase)
    printToAll(--[[ui:turn.phaseSix]]"Phase 6) Victory Check.")
    MoveGamePanel("All")
    --display info on panel
    self.clearButtons()
    FellowshipTrack = math.floor((getObjectFromGUID("6b62ef").getPosition().x - 5.0) / 1.58)
    CorruptionTrack = math.floor((getObjectFromGUID("abe1b3").getPosition().x - 5.0) / 1.58)
    ShadowVP = math.floor((getObjectFromGUID("976dbc").getPosition().x + 23.65) / 1.64)
    FreePeoplesVP = math.floor((getObjectFromGUID("d0b340").getPosition().x + 23.65) / 1.64)
    if FellowshipTrack < 0 then
        FellowshipTrack = 0
    elseif FellowshipTrack > 12 then
        FellowshipTrack = 12
    end

    if CorruptionTrack < 0 then
        CorruptionTrack = 0
    elseif CorruptionTrack > 12 then
        CorruptionTrack = 12
    end

    if ShadowVP < 0 then
        ShadowVP = 0
    elseif ShadowVP > 10 then
        ShadowVP = 10
    end

    if FreePeoplesVP < 0 then
        FreePeoplesVP = 0
    elseif FreePeoplesVP > 10 then
        FreePeoplesVP = 10
    end

    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[text:turn.victory]]"Phase 6) Victory Check.\n\nFellowship Track: " ..
                FellowshipTrack ..
                " of 12\nCorruption Track: " ..
                CorruptionTrack ..
                " of 12\n\nShadow Victory Points: " ..
                ShadowVP .. " of 10\nFree Peoples Victory Points: " .. FreePeoplesVP .. " of 4"--[[/text]],
            position = { 0, 0.1, 0 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "Continue",
            function_owner = self,
            label = --[[ui:setup.next]]"Continue",
            position = { 0, 0.1, 1.2 },
            width = 1600,
            height = 200,
            color = Colors.White,
            font_size = 100
        }
    )
    function Continue()
        NextStep = StepType.EndTurn
        Step = StepType.Empty
    end
    -- Continue is still available after a Ring victory. Do not announce a second winner.
    local bearerId = Global.call("GetIDs").Companions.TheRingBearers
    local bearers = bearerId and getObjectFromGUID(bearerId)
    if CorruptionTrack == 12 or (bearers and bearers.getGMNotes():find("Region:Crack of Doom;", 1, true)) then return end
    if ShadowVP >= 10 then
        broadcastToAll(--[[ui:turn.shadowVictory]]"Shadow Military Victory Detected!", { 1, 1, 0 })
        Global.call("PlaySound", { ID = 5 })
    elseif FreePeoplesVP >= 4 then
        broadcastToAll(--[[ui:turn.freeVictory]]"Free Peoples Military Victory Detected!", { 1, 1, 0 })
        Global.call("PlaySound", { ID = 3 })
    end
end

function CreateBasicMenu()
    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:turn.basic]]"Basic Scripts:",
            position = { 0, 0.1, -1.2 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "BasicGatherActionDice",
            function_owner = self,
            label = --[[ui:turn.gather]]"Gather Action Dice",
            position = { 0, 0.1, -0.9 },
            width = 1600,
            height = 150,
            color = Colors.White,
            font_size = 75,
            tooltip = --[[ui:turn.gatherHint]]"Gather Action Dice for all players and increment the round count by 1."
        }
    )
    self.createButton(
        {
            click_function = "BasicRollActionDice",
            function_owner = self,
            label = --[[ui:turn.roll]]"Roll Action Dice",
            position = { 0, 0.1, -0.6 },
            width = 1600,
            height = 150,
            color = Colors.White,
            font_size = 75,
            tooltip = --[[ui:turn.rollHint]]"Roll Action Dice."
        }
    )
    if CompactMode then
        self.createButton(
            {
                click_function = "BasicGatherActionDice",
                function_owner = self,
                label = --[[ui:turn.gather]]"Gather Action Dice",
                position = { 5.45, 54.5, 1.72 },
                rotation = { 90, 270, 0 },
                scale = { 2, 0.5, 0.5 },
                width = 1000,
                height = 100,
                color = Colors.White,
                font_size = 100,
                tooltip = --[[ui:turn.gatherHint]]"Gather Action Dice for all players and increment the round count by 1."
            }
        )
        self.createButton(
            {
                click_function = "BasicRollActionDice",
                function_owner = self,
                label = --[[ui:turn.roll]]"Roll Action Dice",
                position = { 5.65, 54.5, 1.72 },
                rotation = { 90, 270, 0 },
                scale = { 2, 0.5, 0.5 },
                width = 1000,
                height = 100,
                color = Colors.White,
                font_size = 100,
                tooltip = --[[ui:turn.rollAll]]"Roll Action Dice for all players."
            }
        )
    end

    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[text:turn.round]]"Round: " .. Round--[[/text]],
            position = { 0, 0.1, 1 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "IncRound",
            function_owner = self,
            label = "+",
            position = { 0.75, 0.1, 1 },
            color = Colors.White,
            width = 100,
            height = 100,
            font_size = 100,
            font_color = { 0, 0, 0 },
            tooltip =
            --[[ui:turn.increase]]"Increment round count by 1.\n(Clicking Gather Action Dice automatically increments the round count)."
        }
    )
    self.createButton(
        {
            click_function = "DecRound",
            function_owner = self,
            label = "-",
            position = { -0.75, 0.1, 1 },
            color = Colors.White,
            width = 100,
            height = 100,
            font_size = 100,
            font_color = { 0, 0, 0 },
            tooltip = --[[ui:turn.decrease]]"Decrement round count by 1."
        }
    )
    function BasicGatherActionDice()
        self.clearButtons()
        self.createButton(
            {
                click_function = "Nothing",
                function_owner = self,
                label = --[[ui:turn.gathering]]"Gathering Action Dice",
                position = { 0, 0.1, -0.5 },
                width = 0,
                height = 0,
                font_size = 100,
                font_color = { 1, 1, 1 }
            }
        )
        Round = Round + 1
        NextStep = StepType.BasicMenu
        startLuaCoroutine(self, "GatherActionDiceCoroutine")
        Wait.time(
            function ()
                Step = StepType.Empty
            end,
            2
        )
    end

    function BasicRollActionDice()
        self.clearButtons()
        self.createButton(
            {
                click_function = "Nothing",
                function_owner = self,
                label = --[[ui:turn.rolling]]"Rolling Action Dice",
                position = { 0, 0.1, -0.5 },
                width = 0,
                height = 0,
                font_size = 100,
                font_color = { 1, 1, 1 }
            }
        )
        NextStep = StepType.BasicMenu
        startLuaCoroutine(self, "RollActionDiceCoroutine")
        Wait.time(
            function ()
                Step = StepType.Empty
            end,
            2
        )
    end

    function IncRound()
        Round = Round + 1
        Step = StepType.Empty
    end

    function DecRound()
        Round = Round - 1
        if Round < 1 then
            Round = 1
        end

        Step = StepType.Empty
    end
end

function CreateBeginMenu()
    LordsOfMiddleEarth = false
    WarriorsOfMiddleEarth = false

    MoveGamePanel("All")

    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:panel.seatBlue]]"Blue Seat\nFree Peoples Player 1 (Gondor)",
            position = { -7.6, 79, 1.7 },
            rotation = { 90, 90, 0 },
            scale = { 4, 1, 1 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 0.4, 0.4, 1 }
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:panel.seatRed]]"Red Seat\nShadow Player 1 (Witch-King)",
            position = { 7.6, 28, 1.7 },
            rotation = { 90, 270, 0 },
            scale = { 4, 1, 1 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 1, 0, 0 }
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:panel.seatYellow]]"Yellow Seat\nShadow Player 2 (Saruman)",
            position = { 7.6, 79, 1.7 },
            rotation = { 90, 270, 0 },
            scale = { 4, 1, 1 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 1, 1, 0 }
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:panel.seatGreen]]"Green Seat\nFree Peoples Player 2 (Rohan)",
            position = { -7.6, 28, 1.7 },
            rotation = { 90, 90, 0 },
            scale = { 4, 1, 1 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 0, 1, 0 }
        }
    )

    local playerRed_buttonData = {
        click_function = "Nothing",
        function_owner = self,
        label = --[[ui:panel.red]]"Shadow (Player 1): ",
        position = { 0, 0.1, -0.6 },
        width = 0,
        height = 0,
        font_size = 100,
        font_color = { 1, 0.4, 0.4 }
    }

    if Player.Red.steam_name ~= nil then
        playerRed_buttonData.label = playerRed_buttonData.label .. Player.Red.steam_name
    else
        playerRed_buttonData.label = playerRed_buttonData.label .. --[[ui:panel.redEmpty]]"Choose red seat"
    end

    if Player.Blue.steam_name ~= nil then
        self.createButton(
            {
                click_function = "Nothing",
                function_owner = self,
                label = --[[ui:panel.blue]]"Free Peoples (Player 2): " .. Player.Blue.steam_name,
                position = { 0, 0.1, 0 },
                width = 0,
                height = 0,
                font_size = 100,
                font_color = { 0.4, 0.4, 1 }
            }
        )
    else
        self.createButton(
            {
                click_function = "Nothing",
                function_owner = self,
                label = --[[ui:panel.blueEmpty]]"Free Peoples (Player 2): Choose blue seat",
                position = { 0, 0.1, 0 },
                width = 0,
                height = 0,
                font_size = 100,
                font_color = { 0.4, 0.4, 1 }
            }
        )
    end

    if Player.Yellow.steam_name ~= nil then
        self.createButton(
            {
                click_function = "Nothing",
                function_owner = self,
                label = --[[ui:panel.yellow]]"Shadow (Player 3): " .. Player.Yellow.steam_name,
                position = { 0, 0.1, -0.4 },
                width = 0,
                height = 0,
                font_size = 100,
                font_color = { 1, 1, 0.4 }
            }
        )
    end

    if Player.Green.steam_name ~= nil then
        self.createButton(
            {
                click_function = "Nothing",
                function_owner = self,
                label = --[[ui:panel.green]]"Free Peoples (Player 4): " .. Player.Green.steam_name,
                position = { 0, 0.1, 0.2 },
                width = 0,
                height = 0,
                font_size = 100,
                font_color = { 0.4, 1, 0.4 }
            }
        )
    end

    self.createButton(
        {
            click_function = "ClickBegin",
            function_owner = self,
            label = --[[ui:panel.begin]]"Begin the Journey",
            position = { 0, 0.1, 0.75 },
            width = 1500,
            height = 300,
            font_size = 175,
            color = Colors.White,
            tooltip = --[[ui:panel.beginHint]]"Start setting up the game with Scripted assistance."
        }
    )

    self.createButton(
        {
            click_function = "ClickNoScripting",
            function_owner = self,
            label = --[[ui:panel.manual]]"No Scripting Please",
            position = { -0.8, 0.1, 1.4 },
            width = 600,
            height = 100,
            font_size = 50,
            color = Colors.White,
            tooltip = --[[ui:panel.manualHint]]"Turn off scripting."
        }
    )

    if Global.getVar("Mute") then
        self.createButton(
            {
                click_function = "ToggleMute",
                function_owner = self,
                label = --[[ui:panel.soundOff]]"Sound Effects: OFF",
                position = { 0.8, 0.1, 1.4 },
                width = 600,
                height = 100,
                font_size = 50,
                color = Colors.White,
                tooltip = --[[ui:panel.enableSound]]"Click to toggle Sound Effects ON."
            }
        )
    else
        self.createButton(
            {
                click_function = "ToggleMute",
                function_owner = self,
                label = --[[ui:panel.soundOn]]"Sound Effects: ON",
                position = { 0.8, 0.1, 1.4 },
                width = 600,
                height = 100,
                font_size = 50,
                color = Colors.ButtonSelected,
                tooltip = --[[ui:panel.disableSound]]"Click to toggle Sound Effects OFF."
            }
        )
    end

    function ClickBegin()
        self.clearButtons()
        --Music Violin
        Global.call("PlaySound", { ID = 0 })
        NextStep = StepType.PlayersMenu
        Step = StepType.Empty
    end

    function ClickNoScripting()
        self.clearButtons()
        NextStep = StepType.KillGamePanel
        Step = StepType.Empty
    end

    function ToggleMute()
        Global.call("SetMute", { muted = not Global.getVar("Mute") })
    end
end

function CreatePlayersMenu()
    self.clearButtons()

    local title = CreateTextData(--[[ui:panel.count]]"How Many Players?", 150, -1.2)
    self.createButton(title)

    local button_1vs1 = CreateButton(--[[ui:panel.duel]]"2-Player (1 vs 1)", 75, 1600, 150, -0.6)
    button_1vs1.click_function = "Choose1v1"
    button_1vs1.tooltip = --[[ui:panel.duelHint]]"Player 1 (Blue): The Free Peoples\n    vs.\nPlayer 2 (Red): The Shadow"

    local button_1vs2 = CreateButton(--[[ui:panel.three]]"3-Player (1 vs 2)", 75, 1600, 150, -0.3)
    button_1vs2.click_function = "Choose1v2"
    button_1vs2.tooltip =
        --[[ui:panel.threeHint]]"Player 1 (Blue): The Free Peoples\n  " ..
        "  vs.\nPlayer 2 (Red): The Witch-king (the Sauron Nation)\n" ..
        "Player 3 (Yellow): Saruman & Allies (Isengard and Southron & Easterling Nations)"

    local button_2vs2 = CreateButton(--[[ui:panel.four]]"4-Player (2 vs 2)", 75, 1600, 150, 0)
    button_2vs2.click_function = "Choose2v2"
    button_2vs2.tooltip =
        --[[ui:panel.fourHint]]"Player 1 (Blue): Gondor (Gondor,Elves)\n" ..
        "Player 2 (Green): Rohan (Rohan,North,Dwarves)\n  " ..
        "  vs.\nPlayer 3 (Red): The Witch-king (Sauron)\n" ..
        "Player 4 (Yellow): Saruman & Allies (Isengard,Southrons & Easterlings)"

    local button_1vs1_compact = CreateButton(--[[ui:panel.compact]]"2-Player (Compact Mode)", 75, 1600, 150, 0.5)
    button_1vs1_compact.click_function = "Choose1v1Compact"
    button_1vs1_compact.tooltip = --[[ui:panel.compactHint]]"Player 1 (Blue): The Free Peoples\n  " ..
        "  vs.\nPlayer 2 (Red): The Shadow\n" ..
        "\nCompact Mode: Rearrange the layout the way Mr. Thorpe prefers\n" ..
        "(Players sit next to each other)."

    local buttons = {
        {
            ButtonData = button_1vs1,
            SelectCondition = (VersusMode == VersusType.OneVersusOne and not CompactMode)
        },
        {
            ButtonData = button_1vs2,
            SelectCondition = (VersusMode == VersusType.OneVersusTwo)
        },
        {
            ButtonData = button_2vs2,
            SelectCondition = (VersusMode == VersusType.TwoVersusTwo)
        },
        {
            ButtonData = button_1vs1_compact,
            SelectCondition = (VersusMode == VersusType.OneVersusOne and CompactMode)
        }
    }

    CreateToggleButtons(buttons)

    local continueButton = CreateButton(--[[ui:panel.continue]]"Continue (" .. VersusMode .. ")", 100, 1600, 200, 1)
    continueButton.click_function = "Continue"
    self.createButton(continueButton)

    function Choose1v1()
        VersusMode = VersusType.OneVersusOne
        CompactMode = false
        NextStep = StepType.PlayersMenu
        Step = StepType.Empty
    end

    function Choose1v2()
        VersusMode = VersusType.OneVersusTwo
        CompactMode = false
        NextStep = StepType.PlayersMenu
        Step = StepType.Empty
    end

    function Choose2v2()
        VersusMode = VersusType.TwoVersusTwo
        CompactMode = false
        NextStep = StepType.PlayersMenu
        Step = StepType.Empty
    end

    function Choose1v1Compact()
        VersusMode = VersusType.OneVersusOne
        CompactMode = true
        NextStep = StepType.PlayersMenu
        Step = StepType.Empty
    end

    function Continue()
        NextStep = StepType.ExpansionMenu
        Global.setVar("CompactMode", CompactMode)

        --update here so BotF can benefit if it is used
        if CompactMode then
            local GlobalSpots = Global.getTable("Spots")
            GlobalSpots.CompanionCards.Separated = GlobalSpots.Compact.CompanionCards.Separated
            GlobalSpots.CompanionCards.Searched = GlobalSpots.Compact.CompanionCards.Searched
            Global.setTable("Spots", GlobalSpots)
            Spots.ShadowDiceBox = Spots.CompactShadowUsedDice
            Spots.FreePeoplesDiceBox = Spots.CompactFreePeoplesUsedDice
        end

        if VersusMode == VersusType.OneVersusOne or CompactMode then
            --remove Yellow Label
            --remove Green and Yellow hand zones
            getObjectFromGUID("588435").destruct()
            --remove green hand
            getObjectFromGUID("71d77a").destruct()
            --remove yellow hand
            getObjectFromGUID("c6a821").destruct()
            --remove Blue Label
            getObjectFromGUID("a3fdbb").destruct()
            --remove Green Label
            getObjectFromGUID("c2de22").destruct()
            --remove Red Label
            getObjectFromGUID("039537").destruct()
        elseif VersusMode == VersusType.OneVersusTwo then
            --remove Green hand zone
            getObjectFromGUID("588435").destruct()
            --remove green hand
            getObjectFromGUID("c6a821").destruct()
            --remove Blue Label
            getObjectFromGUID("a3fdbb").destruct()
            --remove Green Label
        end

        Step = StepType.Empty
    end
end

function GetButtonColor(selected)
    if selected then
        return Colors.ButtonSelected
    else
        return Colors.White
    end
end

function CreateExpansionMenu()
    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:setup.expansions]]"Expansion Content?",
            position = { 0, 0.1, -1.3 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 1, 1, 1 }
        }
    )

    if LordsOfMiddleEarth then
        self.createButton(
            {
                click_function = "ToggleLoME",
                function_owner = self,
                label = --[[ui:setup.LoMEOn]]"Included: Lords of Middle-Earth",
                position = { 0, 0.1, -0.9 },
                width = 1800,
                height = 150,
                color = Colors.ButtonSelected,
                font_size = 80,
                tooltip = --[[ui:setup.disable]]"Click to exclude."
            }
        )
    else
        self.createButton(
            {
                click_function = "ToggleLoME",
                function_owner = self,
                label = --[[ui:setup.LoMEOff]]"Excluded: Lords of Middle-Earth",
                position = { 0, 0.1, -0.9 },
                width = 1800,
                height = 150,
                color = Colors.White,
                font_size = 80,
                tooltip = --[[ui:setup.enable]]"Click to include."
            }
        )
    end

    if WarriorsOfMiddleEarth then
        self.createButton(
            {
                click_function = "ToggleWoME",
                function_owner = self,
                label = --[[ui:setup.WoMEOn]]"Included: Warriors of Middle-Earth",
                position = { 0, 0.1, -0.6 },
                width = 1800,
                height = 150,
                color = Colors.ButtonSelected,
                font_size = 80,
                tooltip = --[[ui:setup.disable]]"Click to exclude."
            }
        )
    else
        self.createButton(
            {
                click_function = "ToggleWoME",
                function_owner = self,
                label = --[[ui:setup.WoMEOff]]"Excluded: Warriors of Middle-Earth",
                position = { 0, 0.1, -0.6 },
                width = 1800,
                height = 150,
                color = Colors.White,
                font_size = 80,
                tooltip = --[[ui:setup.enable]]"Click to include."
            }
        )
    end

    if KingsOfMiddleEarth then
        self.createButton(
            {
                click_function = "ToggleKoME",
                function_owner = self,
                label = --[[ui:setup.KoMEOn]]"Included: Kings of Middle-Earth",
                position = { 0, 0.1, -0.3 },
                width = 1800,
                height = 150,
                color = Colors.ButtonSelected,
                font_size = 80,
                tooltip = --[[ui:setup.disable]]"Click to exclude."
            }
        )
    else
        self.createButton(
            {
                click_function = "ToggleKoME",
                function_owner = self,
                label = --[[ui:setup.KoMEOff]]"Excluded: Kings of Middle-Earth",
                position = { 0, 0.1, -0.3 },
                width = 1800,
                height = 150,
                color = Colors.White,
                font_size = 80,
                tooltip = --[[ui:setup.enable]]"Click to include."
            }
        )
    end

    if TheBreakingOfTheFellowship then
        self.createButton(
            {
                click_function = "ToggleBotF",
                function_owner = self,
                label = --[[ui:setup.BotFOn]]"Included: The Breaking of the Fellowship",
                position = { 0, 0.1, 0.05 },
                width = 1400,
                height = 100,
                color = Colors.ButtonSelected,
                font_size = 70,
                tooltip = --[[ui:setup.disableBotF]]"Click to exclude: The Breaking of the Fellowship (a mini-expansion)."
            }
        )
    else
        self.createButton(
            {
                click_function = "ToggleBotF",
                function_owner = self,
                label = --[[ui:setup.BotFOff]]"Excluded: The Breaking of the Fellowship",
                position = { 0, 0.1, 0.05 },
                width = 1400,
                height = 100,
                color = Colors.White,
                font_size = 70,
                tooltip = --[[ui:setup.enableBotF]]"Click to include: The Breaking of the Fellowship (a mini-expansion)."
            }
        )
    end

    if HuntForTheRing then
        self.createButton(
            {
                click_function = "ToggleHftR",
                function_owner = self,
                label = --[[ui:setup.HftROn]]"Included: The Hunt for the Ring",
                position = { 0, 0.1, 0.35 },
                width = 1400,
                height = 100,
                color = Colors.ButtonSelected,
                font_size = 70,
                tooltip = --[[ui:setup.disableHftR]]"Click to exclude.\nTThis is a mini-expansion from The Hunt for the Ring."
            }
        )
    else
        self.createButton(
            {
                click_function = "ToggleHftR",
                function_owner = self,
                label = --[[ui:setup.HftROff]]"Excluded: The Hunt for the Ring",
                position = { 0, 0.1, 0.35 },
                width = 1400,
                height = 100,
                color = Colors.White,
                font_size = 70,
                tooltip = --[[ui:setup.enableHftR]]"Click to include.\nThis is a mini-expansion from The Hunt for the Ring."
            }
        )
    end

    if TheFateOfErebor then
        self.createButton(
            {
                click_function = "ToggleTFoE",
                function_owner = self,
                label = --[[ui:setup.TFoEOn]]"Included: The Fate of Erebor",
                position = { 0, 0.1, 0.65 },
                width = 1400,
                height = 100,
                color = Colors.ButtonSelected,
                font_size = 70,
                tooltip = --[[ui:setup.disableTFoE]]"Click to exclude.\nThe Fate of Erebor is a mini-expansion from the Battle of the Five Armies."
            }
        )
    else
        self.createButton(
            {
                click_function = "ToggleTFoE",
                function_owner = self,
                label = --[[ui:setup.TFoEOff]]"Excluded: The Fate of Erebor",
                position = { 0, 0.1, 0.65 },
                width = 1400,
                height = 100,
                color = Colors.White,
                font_size = 70,
                tooltip = --[[ui:setup.enableTFoE]]"Click to include.\nThe Fate of Erebor is a mini-expansion from the Battle of the Five Armies."
            }
        )
    end

    self.createButton(
        {
            click_function = "Continue",
            function_owner = self,
            label = --[[ui:setup.next]]"Continue",
            position = { 0, 0.1, 1.3 },
            width = 1800,
            height = 200,
            color = Colors.White,
            font_size = 100
        }
    )

    function ToggleLoME()
        LordsOfMiddleEarth = not LordsOfMiddleEarth
        NextStep = StepType.ExpansionMenu
        Step = StepType.Empty
    end

    function ToggleWoME()
        WarriorsOfMiddleEarth = not WarriorsOfMiddleEarth
        NextStep = StepType.ExpansionMenu
        Step = StepType.Empty
    end

    function ToggleKoME()
        KingsOfMiddleEarth = not KingsOfMiddleEarth
        NextStep = StepType.ExpansionMenu
        Step = StepType.Empty
    end

    function ToggleBotF()
        TheBreakingOfTheFellowship = not TheBreakingOfTheFellowship
        NextStep = StepType.ExpansionMenu
        Step = StepType.Empty
    end

    function ToggleTFoE()
        TheFateOfErebor = not TheFateOfErebor
        NextStep = StepType.ExpansionMenu
        Step = StepType.Empty
    end

    function ToggleHftR()
        HuntForTheRing = not HuntForTheRing
        NextStep = StepType.ExpansionMenu
        Step = StepType.Empty
    end

    function Continue()
        self.clearButtons()
        NextStep = StepType.SetupUnits
        Step = StepType.Empty
    end
end

function CreateHuntForTheRingMenu()
    self.clearButtons()
    SPTCount = 0
    FPTCount = 0

    if not HuntForTheRing then
        ClearExpansionContent("HftR;")
        NextStep = StepType.TheFateOfEreborMenu
        Step = StepType.Empty
        return
    end

    local IDs = Global.call("GetIDs")

    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:setup.hunt]]"Hunt for the Ring",
            position = { 0, 0.1, -1.3 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 1, 1, 1 }
        }
    )
    if HftRSPT1 then
        SPTCount = SPTCount + 1
        self.createButton(
            {
                click_function = "ToggleHftRSPT1",
                function_owner = self,
                label = --[[ui:setup.shadowPoliticsOn]]"Included: Shadow Token (Advance political track)",
                position = { 0, 0.1, -0.8 },
                width = 1800,
                height = 150,
                color = { 1, 0.4, 0.4 },
                font_color = Colors.ButtonSelected,
                font_size = 70,
                tooltip = --[[ui:setup.disableToken]]"Click to exclude this token."
            }
        )
    else
        self.createButton(
            {
                click_function = "ToggleHftRSPT1",
                function_owner = self,
                label = --[[ui:setup.shadowPoliticsOff]]"Excluded: Shadow Token (Advance political track)",
                position = { 0, 0.1, -0.8 },
                width = 1800,
                height = 150,
                color = Colors.White,
                font_size = 70,
                tooltip = --[[ui:setup.enableToken]]"Click to include this token."
            }
        )
    end

    if HftRSPT2 then
        SPTCount = SPTCount + 1
        self.createButton(
            {
                click_function = "ToggleHftRSPT2",
                function_owner = self,
                label = --[[ui:setup.shadowMoveOn]]"Included: Shadow Token (Move Nazgul and minions)",
                position = { 0, 0.1, -0.5 },
                width = 1800,
                height = 150,
                color = { 1, 0.4, 0.4 },
                font_color = Colors.ButtonSelected,
                font_size = 70,
                tooltip = --[[ui:setup.disableToken]]"Click to exclude this token."
            }
        )
    else
        self.createButton(
            {
                click_function = "ToggleHftRSPT2",
                function_owner = self,
                label = --[[ui:setup.shadowMoveOff]]"Excluded: Shadow Token (Move Nazgul and minions)",
                position = { 0, 0.1, -0.5 },
                width = 1800,
                height = 150,
                color = Colors.White,
                font_size = 70,
                tooltip = --[[ui:setup.enableToken]]"Click to include this token."
            }
        )
    end

    if HftRFPT1 then
        FPTCount = FPTCount + 1
        self.createButton(
            {
                click_function = "ToggleHftRFPT1",
                function_owner = self,
                label = --[[ui:setup.freePoliticsOn]]"Included: Free Peoples Token (Advance political track)",
                position = { 0, 0.1, 0 },
                width = 1800,
                height = 150,
                color = { 0.4, 0.4, 1 },
                font_color = Colors.ButtonSelected,
                font_size = 70,
                tooltip = --[[ui:setup.disableToken]]"Click to exclude this token."
            }
        )
    else
        self.createButton(
            {
                click_function = "ToggleHftRFPT1",
                function_owner = self,
                label = --[[ui:setup.freePoliticsOff]]"Excluded: Free Peoples Token (Advance political track)",
                position = { 0, 0.1, 0 },
                width = 1800,
                height = 150,
                color = Colors.White,
                font_size = 70,
                tooltip = --[[ui:setup.enableToken]]"Click to include this token."
            }
        )
    end

    if HftRFPT2 then
        FPTCount = FPTCount + 1
        self.createButton(
            {
                click_function = "ToggleHftRFPT2",
                function_owner = self,
                label = --[[ui:setup.freeDrawOn]]"Included: Free Peoples Token (Draw event card)",
                position = { 0, 0.1, 0.3 },
                width = 1800,
                height = 150,
                color = { 0.4, 0.4, 1 },
                font_color = Colors.ButtonSelected,
                font_size = 70,
                tooltip = --[[ui:setup.disableToken]]"Click to exclude this token."
            }
        )
    else
        self.createButton(
            {
                click_function = "ToggleHftRFPT2",
                function_owner = self,
                label = --[[ui:setup.freeDrawOff]]"Excluded: Free Peoples Token (Draw event card)",
                position = { 0, 0.1, 0.3 },
                width = 1800,
                height = 150,
                color = Colors.White,
                font_size = 70,
                tooltip = --[[ui:setup.enableToken]]"Click to include this token."
            }
        )
    end

    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[text:setup.tokens]]"Shadow has " .. SPTCount .. " tokens. Free Peoples has " .. FPTCount .. " tokens."--[[/text]],
            position = { 0, 0.1, 1 },
            width = 0,
            height = 0,
            font_size = 70,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "Continue",
            function_owner = self,
            label = --[[ui:setup.next]]"Continue",
            position = { 0, 0.1, 1.3 },
            width = 1800,
            height = 200,
            color = Colors.White,
            font_size = 100
        }
    )
    function ToggleHftRSPT1()
        HftRSPT1 = not HftRSPT1
        NextStep = StepType.HuntForTheRingMenu
        Step = StepType.Empty
    end

    function ToggleHftRSPT2()
        HftRSPT2 = not HftRSPT2
        NextStep = StepType.HuntForTheRingMenu
        Step = StepType.Empty
    end

    function ToggleHftRFPT1()
        HftRFPT1 = not HftRFPT1
        NextStep = StepType.HuntForTheRingMenu
        Step = StepType.Empty
    end

    function ToggleHftRFPT2()
        HftRFPT2 = not HftRFPT2
        NextStep = StepType.HuntForTheRingMenu
        Step = StepType.Empty
    end

    function Continue()
        self.clearButtons()
        printToAll(--[[text:setup.shadowAward]]"The Shadow received " .. SPTCount .. " Action Tokens from The Hunt for the Ring."--[[/text]])
        if HftRSPT1 then
            getObjectFromGUID(IDs.HftR.ShadowToken1).setPositionSmooth({ 12.5, 1.02, -33 }, false, true)
        end

        if HftRSPT2 then
            getObjectFromGUID(IDs.HftR.ShadowToken2).setPositionSmooth({ 12.5, 1.02, -35 }, false, true)
        end

        printToAll(--[[text:setup.freeAward]]"The Free Peoples received " .. FPTCount .. " Action Tokens from The Hunt for the Ring."--[[/text]])
        if CompactMode then
            if HftRFPT1 then
                getObjectFromGUID(IDs.HftR.FreePeoplesToken1).setPositionSmooth({ -13, 1.02, -33 }, false,
                    true)
            end

            if HftRFPT2 then
                getObjectFromGUID(IDs.HftR.FreePeoplesToken2).setPositionSmooth({ -13, 1.02, -35 }, false,
                    true)
            end
        else
            if HftRFPT1 then
                getObjectFromGUID(IDs.HftR.FreePeoplesToken1).setPositionSmooth({ -17, 1.02, 27.5 }, false,
                    true)
            end

            if HftRFPT2 then
                getObjectFromGUID(IDs.HftR.FreePeoplesToken2).setPositionSmooth({ -19, 1.02, 27.5 }, false,
                    true)
            end
        end

        NextStep = StepType.TheFateOfEreborMenu
        Step = StepType.Empty
    end
end

function CreateTFoEMenu()
    self.clearButtons()

    if TheFateOfErebor then
        self.createButton(
            {
                click_function = "Nothing",
                function_owner = self,
                label = --[[ui:setup.erebor]]"The Fate of Erebor",
                position = { 0, 0.1, -1.3 },
                width = 0,
                height = 0,
                font_size = 150,
                font_color = { 1, 1, 1 }
            }
        )
        if TheFateOfErebor_NewCities then
            self.createButton(
                {
                    click_function = "ToggleNewCities",
                    function_owner = self,
                    label = --[[ui:setup.citiesOn]]"Included: New Cities",
                    position = { 0, 0.1, 0 },
                    width = 1400,
                    height = 100,
                    color = Colors.ButtonSelected,
                    font_size = 100,
                    tooltip =
                    --[[ui:setup.disableCities]]"Click to exclude.\nNew Cities is an optional setup in The Fate of Erebor, that changes the Towns of Ered Luin and South Rhun to Cities."
                }
            )
        else
            self.createButton(
                {
                    click_function = "ToggleNewCities",
                    function_owner = self,
                    label = --[[ui:setup.citiesOff]]"Excluded: New Cities",
                    position = { 0, 0.1, 0 },
                    width = 1400,
                    height = 100,
                    color = Colors.White,
                    font_size = 100,
                    tooltip =
                    --[[ui:setup.enableCities]]"Click to include.\nNew Cities is an optional setup in The Fate of Erebor, that changes the Towns of Ered Luin and South Rhun to Cities."
                }
            )
        end

        self.createButton(
            {
                click_function = "Continue",
                function_owner = self,
                label = --[[ui:setup.next]]"Continue",
                position = { 0, 0.1, 1.3 },
                width = 1800,
                height = 200,
                color = Colors.White,
                font_size = 100
            }
        )
        function ToggleNewCities()
            TheFateOfErebor_NewCities = not TheFateOfErebor_NewCities
            NextStep = StepType.TheFateOfEreborMenu
            Step = StepType.Empty
        end

        function Continue()
            self.clearButtons()
            if not TheFateOfErebor then
                TheFateOfErebor_NewCities = false
            end

            NextStep = StepType.TreebeardPromoMenu
            Step = StepType.Empty
        end
    else
        NextStep = StepType.TreebeardPromoMenu
        Step = StepType.Empty
    end
end

function CreateTreebeardPromoMenu()
    function TreebeardMenuNext()
        self.clearButtons()

        if LordsOfMiddleEarth then
            NextStep = StepType.StartingGuideMenu
        else
            NextStep = StepType.SetupExpansions
        end

        Step = StepType.Empty
    end

    -- use only one revised version
    if WarriorsOfMiddleEarth then
        TreebeardMenuNext()
        return
    end

    ShowTitleText(--[[ui:setup.tree]]"Select Treebeard Content")

    local noTreebeardButtonData = CreateButton(--[[ui:setup.noTree]]"No Treebeard", 80, 1800, 150, -0.6)
    noTreebeardButtonData.click_function = "SelectNoTreebeard"
    noTreebeardButtonData.tooltip = --[[ui:setup.noTreeHint]]"Do not include Treebeard Promotional Character Card."

    local addTreebeardButtonData = CreateButton(--[[ui:setup.newTree]]"Revised Treebeard", 80, 1800, 150, -0.3)
    addTreebeardButtonData.click_function = "SelectAddTreebeard"
    addTreebeardButtonData.tooltip =
    --[[ui:setup.newTreeHint]]"Select the Revised Promotional Treebeard Character Card.\n(adds Root and Branch! ability)."

    local selectedButton = {}

    if AddTreebeardPromo then
        selectedButton = addTreebeardButtonData
    else
        selectedButton = noTreebeardButtonData
    end

    selectedButton.label = --[[text:setup.selected]]"Selected: " .. selectedButton.label--[[/text]]
    selectedButton.color = Colors.ButtonSelected

    self.createButton(noTreebeardButtonData)
    self.createButton(addTreebeardButtonData)

    local continueButtonData = CreateButton(--[[ui:setup.next]]"Continue", 100, 1800, 200, 1.3)
    continueButtonData.click_function = "TreebeardMenuNext"
    continueButtonData.tooltip = --[[ui:setup.treeHint]]"Continue Setup with the currently selected Treebeard option."
    self.createButton(continueButtonData)

    function SelectNoTreebeard()
        AddTreebeardPromo = false
        NextStep = StepType.TreebeardPromoMenu
        Step = StepType.Empty
    end

    function SelectAddTreebeard()
        AddTreebeardPromo = true
        NextStep = StepType.TreebeardPromoMenu
        Step = StepType.Empty
    end
end

function CreateStartingGuideMenu()
    -- If breaking of the fellowship
    if TheBreakingOfTheFellowship then
        if LordsOfMiddleEarth then
            printToAll(
                --[[ui:setup.council]]"\nThe Breaking of the Fellowship skips the Council of Rivendell step from Lords of Middle-Earth.\n"
            )
        end

        CompanionNames[1] = "Gandalf the Grey: The Grey Wanderer"
        CompanionNames[2] = "Strider: Ranger of the North"
        NextStep = StepType.SetupExpansions
        Step = StepType.Empty
    else
        MoveGamePanel("FreePeoples")
        --choose Gandalf or Strider as the fellowship guide
        self.clearButtons()
        self.createButton(
            {
                click_function = "Nothing",
                function_owner = self,
                label = --[[ui:setup.guide]]"Free Peoples\nChoose Fellowship Guide:",
                position = { 0, 0.1, -1.2 },
                width = 0,
                height = 0,
                font_size = 150,
                font_color = { 1, 1, 1 }
            }
        )
        self.createButton(
            {
                click_function = "Nothing",
                function_owner = self,
                label = --[[ui:setup.guideWait]]"Free Peoples\nare choosing the\nFellowship Guide",
                position = { 0, -0.1, -0 },
                rotation = { 180, 180, 0 },
                width = 0,
                height = 0,
                font_size = 150,
                font_color = { 1, 1, 1 }
            }
        )
        if CompanionNames[1] == "Gandalf the Grey: The Grey Wanderer" then
            self.createButton(
                {
                    click_function = "ChooseTheGreyWanderer",
                    function_owner = self,
                    label = --[[ui:setup.gandalf]]"Gandalf the Grey: The Grey Wanderer",
                    position = { 0, 0.1, -0.6 },
                    width = 1600,
                    height = 150,
                    color = Colors.ButtonSelected,
                    font_size = 75,
                    tooltip = --[[ui:setup.original]]"(Original Character)"
                }
            )
            self.createButton(
                {
                    click_function = "ChooseKeeperOfNarya",
                    function_owner = self,
                    label = --[[ui:setup.narya]]"Gandalf the Grey: Keeper of Narya*",
                    position = { 0, 0.1, -0.3 },
                    width = 1600,
                    height = 150,
                    color = Colors.White,
                    font_size = 75,
                    tooltip = --[[ui:setup.alternate]]"(Lords of Middle-Earth Character)"
                }
            )
            self.createButton(
                {
                    click_function = "ChooseRangerOfTheNorth",
                    function_owner = self,
                    label = --[[ui:setup.strider]]"Strider: Ranger of the North",
                    position = { 0, 0.1, 0 },
                    width = 1600,
                    height = 150,
                    color = Colors.White,
                    font_size = 75,
                    tooltip = --[[ui:setup.original]]"(Original Character)"
                }
            )
            self.createButton(
                {
                    click_function = "ChooseDunadan",
                    function_owner = self,
                    label = --[[ui:setup.dunadan]]"Strider: Dúnadan*",
                    position = { 0, 0.1, 0.3 },
                    width = 1600,
                    height = 150,
                    color = Colors.White,
                    font_size = 75,
                    tooltip = --[[ui:setup.alternate]]"(Lords of Middle-Earth Character)"
                }
            )
        elseif CompanionNames[1] == "Gandalf the Grey: Keeper of Narya*" then
            self.createButton(
                {
                    click_function = "ChooseTheGreyWanderer",
                    function_owner = self,
                    label = --[[ui:setup.gandalf]]"Gandalf the Grey: The Grey Wanderer",
                    position = { 0, 0.1, -0.6 },
                    width = 1600,
                    height = 150,
                    color = Colors.White,
                    font_size = 75,
                    tooltip = --[[ui:setup.original]]"(Original Character)"
                }
            )
            self.createButton(
                {
                    click_function = "ChooseKeeperOfNarya",
                    function_owner = self,
                    label = --[[ui:setup.narya]]"Gandalf the Grey: Keeper of Narya*",
                    position = { 0, 0.1, -0.3 },
                    width = 1600,
                    height = 150,
                    color = Colors.ButtonSelected,
                    font_size = 75,
                    tooltip = --[[ui:setup.alternate]]"(Lords of Middle-Earth Character)"
                }
            )
            self.createButton(
                {
                    click_function = "ChooseRangerOfTheNorth",
                    function_owner = self,
                    label = --[[ui:setup.strider]]"Strider: Ranger of the North",
                    position = { 0, 0.1, 0 },
                    width = 1600,
                    height = 150,
                    color = Colors.White,
                    font_size = 75,
                    tooltip = --[[ui:setup.original]]"(Original Character)"
                }
            )
            self.createButton(
                {
                    click_function = "ChooseDunadan",
                    function_owner = self,
                    label = --[[ui:setup.dunadan]]"Strider: Dúnadan*",
                    position = { 0, 0.1, 0.3 },
                    width = 1600,
                    height = 150,
                    color = Colors.White,
                    font_size = 75,
                    tooltip = --[[ui:setup.alternate]]"(Lords of Middle-Earth Character)"
                }
            )
        elseif CompanionNames[1] == "Strider: Ranger of the North" then
            self.createButton(
                {
                    click_function = "ChooseTheGreyWanderer",
                    function_owner = self,
                    label = --[[ui:setup.gandalf]]"Gandalf the Grey: The Grey Wanderer",
                    position = { 0, 0.1, -0.6 },
                    width = 1600,
                    height = 150,
                    color = Colors.White,
                    font_size = 75,
                    tooltip = --[[ui:setup.original]]"(Original Character)"
                }
            )
            self.createButton(
                {
                    click_function = "ChooseKeeperOfNarya",
                    function_owner = self,
                    label = --[[ui:setup.narya]]"Gandalf the Grey: Keeper of Narya*",
                    position = { 0, 0.1, -0.3 },
                    width = 1600,
                    height = 150,
                    color = Colors.White,
                    font_size = 75,
                    tooltip = --[[ui:setup.alternate]]"(Lords of Middle-Earth Character)"
                }
            )
            self.createButton(
                {
                    click_function = "ChooseRangerOfTheNorth",
                    function_owner = self,
                    label = --[[ui:setup.strider]]"Strider: Ranger of the North",
                    position = { 0, 0.1, 0 },
                    width = 1600,
                    height = 150,
                    color = Colors.ButtonSelected,
                    font_size = 75,
                    tooltip = --[[ui:setup.original]]"(Original Character)"
                }
            )
            self.createButton(
                {
                    click_function = "ChooseDunadan",
                    function_owner = self,
                    label = --[[ui:setup.dunadan]]"Strider: Dúnadan*",
                    position = { 0, 0.1, 0.3 },
                    width = 1600,
                    height = 150,
                    color = Colors.White,
                    font_size = 75,
                    tooltip = --[[ui:setup.alternate]]"(Lords of Middle-Earth Character)"
                }
            )
        elseif CompanionNames[1] == "Strider: Dunadan*" then
            self.createButton(
                {
                    click_function = "ChooseTheGreyWanderer",
                    function_owner = self,
                    label = --[[ui:setup.gandalf]]"Gandalf the Grey: The Grey Wanderer",
                    position = { 0, 0.1, -0.6 },
                    width = 1600,
                    height = 150,
                    color = Colors.White,
                    font_size = 75,
                    tooltip = --[[ui:setup.original]]"(Original Character)"
                }
            )
            self.createButton(
                {
                    click_function = "ChooseKeeperOfNarya",
                    function_owner = self,
                    label = --[[ui:setup.narya]]"Gandalf the Grey: Keeper of Narya*",
                    position = { 0, 0.1, -0.3 },
                    width = 1600,
                    height = 150,
                    color = Colors.White,
                    font_size = 75,
                    tooltip = --[[ui:setup.alternate]]"(Lords of Middle-Earth Character)"
                }
            )
            self.createButton(
                {
                    click_function = "ChooseRangerOfTheNorth",
                    function_owner = self,
                    label = --[[ui:setup.strider]]"Strider: Ranger of the North",
                    position = { 0, 0.1, 0 },
                    width = 1600,
                    height = 150,
                    color = Colors.White,
                    font_size = 75,
                    tooltip = --[[ui:setup.original]]"(Original Character)"
                }
            )
            self.createButton(
                {
                    click_function = "ChooseDunadan",
                    function_owner = self,
                    label = --[[ui:setup.dunadan]]"Strider: Dúnadan*",
                    position = { 0, 0.1, 0.3 },
                    width = 1600,
                    height = 150,
                    color = Colors.ButtonSelected,
                    font_size = 75,
                    tooltip = --[[ui:setup.alternate]]"(Lords of Middle-Earth Character)"
                }
            )
        end

        self.createButton(
            {
                click_function = "Nothing",
                function_owner = self,
                label = --[[ui:setup.legend]]"* Lords of Middle Earth Expansion Character.",
                position = { 0, 0.1, 0.9 },
                width = 0,
                height = 0,
                font_size = 50,
                font_color = { 1, 1, 0 }
            }
        )
        self.createButton(
            {
                click_function = "Continue",
                function_owner = self,
                label = --[[ui:setup.next]]"Continue",
                position = { 0, 0.1, 1.2 },
                width = 1600,
                height = 200,
                color = Colors.White,
                font_size = 100
            }
        )
        function ChooseTheGreyWanderer()
            CompanionNames[1] = "Gandalf the Grey: The Grey Wanderer"
            CompanionNames[2] = "Strider: Ranger of the North"
            NextStep = StepType.StartingGuideMenu
            Step = StepType.Empty
        end

        function ChooseKeeperOfNarya()
            CompanionNames[1] = "Gandalf the Grey: Keeper of Narya*"
            CompanionNames[2] = "Strider: Ranger of the North"
            NextStep = StepType.StartingGuideMenu
            Step = StepType.Empty
        end

        function ChooseRangerOfTheNorth()
            CompanionNames[1] = "Strider: Ranger of the North"
            CompanionNames[2] = "Gandalf the Grey: The Grey Wanderer"
            NextStep = StepType.StartingGuideMenu
            Step = StepType.Empty
        end

        function ChooseDunadan()
            CompanionNames[1] = "Strider: Dunadan*"
            CompanionNames[2] = "Gandalf the Grey: The Grey Wanderer"
            NextStep = StepType.StartingGuideMenu
            Step = StepType.Empty
        end

        function Continue()
            NextStep = StepType.SetupExpansions
            Step = StepType.Empty
        end
    end
end

function SetupExpansionsStep()
    self.clearButtons()
    NextStep = StepType.SetupCompanions

    SetupFateOfEreborExpansion()
    coroutine.yield(0)

    SetupLordsExpansion()
    coroutine.yield(0)

    SetupWarriorsExpansion()
    coroutine.yield(0)

    SetupKingsExpansion()
    coroutine.yield(0)

    SetupTreebeardVersion()

    for I = 1, 99 do
        coroutine.yield(0)
    end

    Step = StepType.Empty
end

function ShowTitleText(text)
    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = text,
            position = { 0, 0.1, -1.2 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 1, 1, 1 }
        }
    )
end

function ShowInformationText(text)
    self.clearButtons()
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = text,
            position = { 0, 0.1, 0 },
            width = 0,
            height = 0,
            font_size = 100,
            font_color = { 1, 1, 1 }
        }
    )
end

function ClearExpansionContent(expansionTag)
    for _, Obj in pairs(getAllObjects()) do
        if string.find(Obj.getDescription(), expansionTag) ~= nil then
            getObjectFromGUID(GraveBagId).putObject(Obj)
        end
    end

    --wait for cleanup to finish
    local Done = true
    repeat
        Done = true
        for _, Obj in pairs(getAllObjects()) do
            if string.find(Obj.getDescription(), expansionTag) ~= nil then
                Done = false
            end
        end

        coroutine.yield(0)
    until Done
end

local setupTimeoutFrames = 600

-- Each expansion targets distinct decks. The next expansion may edit those same decks.
local function mergeEventDecks(transfers)
    for _, transfer in ipairs(transfers) do
        local destination, source = transfer[1], transfer[2]
        getObjectFromGUID(destination).putObject(getObjectFromGUID(source))
    end
    local waitingFor
    for _ = 1, setupTimeoutFrames do
        coroutine.yield(0)
        waitingFor = nil
        for _, transfer in ipairs(transfers) do
            if getObjectFromGUID(transfer[2]) then
                waitingFor = transfer[2]
                break
            end
        end
        if not waitingFor then return end
    end
    error("Event deck merge timed out: " .. waitingFor)
end

function SetupFateOfEreborExpansion()
    if not TheFateOfErebor then
        ShowInformationText(--[[ui:setup.removeTFoE]]"Putting away\nThe Fate of Erebor\nMini-Expansion Content")
        ClearExpansionContent("TFoE;")
        return
    end

    ShowInformationText(--[[ui:setup.prepareTFoE]]"Setting up\nThe Fate of Erebor\nMini-Expansion Content")
    local IDs = Global.call("GetIDs")
    Global.call("SetupTheFateOfErebor")

    --setup optional new cities?
    if TheFateOfErebor_NewCities then
        Global.call("SetupTheFateOfErebor_NewCities")
    else
        getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID("c537fa"))
        getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID("2df5ce"))
    end

    --Remove Free Peoples Strategy Event Card #4, #19, and #22, then remove FP character card #17
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.FreePeoplesCharacterEventDeck, ID = IDs.Cards.ThereAndBackAgain, Description = "#17;" }
    )
    coroutine.yield(0)

    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.FreePeoplesStrategyEventDeck, ID = IDs.Cards.BookOfMazarbul, Description = "#4;" }
    )
    coroutine.yield(0)

    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.FreePeoplesStrategyEventDeck, ID = IDs.Cards.KingBrandsMen, Description = "#19;" }
    )
    coroutine.yield(0)

    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.FreePeoplesStrategyEventDeck, ID = IDs.Cards.DainIronfootsGuard, Description = "#22;" }
    )
    coroutine.yield(0)

    --Remove Shadow Event Card #20 and #22 (Orcs Multiplying Again & Monsters Roused)
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.ShadowStrategyEventDeck, ID = IDs.Cards.OrcsMultiplyingAgain, Description = "#20;" }
    )
    coroutine.yield(0)

    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.ShadowStrategyEventDeck, ID = IDs.Cards.MonstersRoused, Description = "#22;" }
    )
    coroutine.yield(0)

    -- Some replacements share both the original title and card number.
    mergeEventDecks({
        { IDs.ShadowStrategyEventDeck, IDs.TFoE.ShadowStrategyEventCards },
        { IDs.FreePeoplesCharacterEventDeck, IDs.TFoE.FreePeoplesCharacterEventCards },
        { IDs.FreePeoplesStrategyEventDeck, IDs.TFoE.FreePeoplesStrategyEventCards }
    })

    --Remove old Gimli Character Cards
    if getObjectFromGUID("78f279") ~= nil then
        if getObjectFromGUID("f86853") ~= nil then
            getObjectFromGUID("f86853").setPositionSmooth(
                getObjectFromGUID("78f279").getPosition(),
                false,
                false
            )
        end

        getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID("78f279"))
    end

    if getObjectFromGUID("af7f13") ~= nil then
        if getObjectFromGUID("de958e") ~= nil then
            getObjectFromGUID("de958e").setPositionSmooth(
                getObjectFromGUID("af7f13").getPosition(),
                false,
                false
            )
        end

        getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID("af7f13"))
    end

    -- If KoME+TFoE then remove Dain and Brand from the game
    if KingsOfMiddleEarth then
        printToAll(--[[ui:setup.kingsRemoved]]"The Fate of Erebor removes King Brand and King Dain Ironfoot from the game.", { 1, 1, 0 })

        if getObjectFromGUID(IDs.Companions.Brand) ~= nil then
            getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID(IDs.Companions.Brand))
        end

        if getObjectFromGUID(IDs.Companions.Dain) ~= nil then
            getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID(IDs.Companions.Dain))
        end

        if getObjectFromGUID("43a6a7") ~= nil then
            getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID("43a6a7"))
        end

        if getObjectFromGUID("754777") ~= nil then
            getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID("754777"))
        end

        if getObjectFromGUID("a90518") ~= nil then
            getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID("a90518"))
        end

        if getObjectFromGUID("d1aa1a") ~= nil then
            getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID("d1aa1a"))
        end

        if getObjectFromGUID("55b8d8") ~= nil then
            getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID("55b8d8"))
        end

        if getObjectFromGUID("9bdfb0") ~= nil then
            getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID("9bdfb0"))
        end
    end
end

function SetupLordsExpansion()
    if not LordsOfMiddleEarth then
        ShowInformationText(--[[ui:setup.removeLoME]]"Putting away\nLords of Middle-Earth\nExpansion Content")
        ClearExpansionContent("LoME;")
        return
    end

    ShowInformationText(--[[ui:setup.prepareLoME]]"Setting up\nLords of Middle-Earth\nExpansion Content")

    SpawnCharactersLords()
    Global.call("UpdateIDs")

    local IDs = Global.call("GetIDs")

    --change next step to Alternate Companions Menu
    NextStep = StepType.AlternateCompanionsMenu

    --Replace Elven Rings
    for I = 1, 3 do
        getObjectFromGUID(IDs.LoME.ElvenRings[I]).setPositionSmooth(
            getObjectFromGUID(IDs.ElvenRings[I]).getPosition(),
            false,
            false
        )
        getObjectFromGUID(IDs.LoME.ElvenRings[I]).setRotation({ 0, 180, 0 })
        getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID(IDs.ElvenRings[I]))
        coroutine.yield(0)
    end

    --Add New Event Cards
    mergeEventDecks({
        { IDs.ShadowCharacterEventDeck, IDs.LoME.ShadowCharacterEventCards },
        { IDs.ShadowStrategyEventDeck, IDs.LoME.ShadowStrategyEventCards },
        { IDs.FreePeoplesCharacterEventDeck, IDs.LoME.FreePeoplesCharacterEventCards },
        { IDs.FreePeoplesStrategyEventDeck, IDs.LoME.FreePeoplesStrategyEventCards }
    })

    --Remove Shadow Event Card #17 (Balrog of Moria)
    Global.call(
        "RemoveObjectFromGame",
        {
            BagID = IDs.ShadowCharacterEventDeck,
            ID = IDs.Cards.BalrogOfMoria,
            Description = "Card;Event;Character;Shadow;"
        }
    )

    --Add 2 Smeagol Tiles (if not using BotF)
    if not TheBreakingOfTheFellowship then
        for T = 1, 2 do
            getObjectFromGUID(IDs.HuntTileBag).putObject(getObjectFromGUID(IDs.LoME.SmeagolTiles[T]))
            coroutine.yield(0)
        end
    end
end

function SetupWarriorsExpansion()
    if not WarriorsOfMiddleEarth then
        ShowInformationText(--[[ui:setup.removeWoME]]"Putting away\nWarriors of Middle-Earth\nExpansion Content")

        --Move Event Discard Spots..
        getObjectFromGUID("61c02b").setPosition({ 40.25, 0.92, -20.00 })
        getObjectFromGUID("b18c8a").setPosition({ -40.25, 0.92, 20.00 })

        ClearExpansionContent("WoME;")
        return
    end

    ShowInformationText(--[[ui:setup.prepareWoME]]"Setting up\nWarriors of Middle-Earth\nExpansion Content")

    SpawnFactions()
    local IDs = Global.call("GetIDs")

    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.FreePeoplesCharacterEventDeck, ID = IDs.Cards.GwaihirTheWindlord, Description = "#15;" }
    )
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.FreePeoplesCharacterEventDeck, ID = IDs.Cards.TheEaglesAreComing, Description = "#18;" }
    )
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.FreePeoplesCharacterEventDeck, ID = IDs.Cards.TheEntsAwakeTreebeard, Description = "#19;" }
    )
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.FreePeoplesCharacterEventDeck, ID = IDs.Cards.TheEntsAwakeHuorns, Description = "#20;" }
    )
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.FreePeoplesCharacterEventDeck, ID = IDs.Cards.TheEntsAwakeEntmoot, Description = "#21;" }
    )
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.FreePeoplesCharacterEventDeck, ID = IDs.Cards.DeadMenOfDunharrow, Description = "#22;" }
    )
    coroutine.yield(0)

    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.ShadowCharacterEventDeck, ID = IDs.Cards.ShelobsLair, Description = "#1;" }
    )
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.ShadowStrategyEventDeck, ID = IDs.Cards.CorsairsOfUmbar, Description = "#10;" }
    )
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.ShadowStrategyEventDeck, ID = IDs.Cards.RageOfTheDunlendings, Description = "#11;" }
    )
    coroutine.yield(0)

    mergeEventDecks({
        { IDs.FreePeoplesCharacterEventDeck, IDs.WoME.FreePeoplesEventCards },
        { IDs.ShadowCharacterEventDeck, IDs.WoME.NotOnAnybodysSideCard },
        { IDs.ShadowStrategyEventDeck, IDs.WoME.ShadowEventCards }
    })
end

function SetupKingsExpansion()
    if not KingsOfMiddleEarth then
        ShowInformationText(--[[ui:setup.removeKoME]]"Putting away\nKings of Middle-Earth\nExpansion Content")
        ClearExpansionContent("KoME;")
        return
    end

    ShowInformationText(--[[ui:setup.prepareKoME]]"Setting up\nKings of Middle-Earth\nExpansion Content")

    SpawnCharactersKings(TheFateOfErebor)
    Global.call("UpdateIDs")
    local IDs = Global.call("GetIDs")

    for _, Obj in pairs(getAllObjects()) do
        if IDs.HuntTiles[Obj.getGUID()] == "KoME" then
            getObjectFromGUID(IDs.HuntTileBag).putObject(Obj)
        end
        getObjectFromGUID(IDs.HuntTileBag).shuffle()
    end

    --Remove Event Cards
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.FreePeoplesCharacterEventDeck, ID = IDs.Cards.HouseOfTheStewards, Description = "#23;" }
    )
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.FreePeoplesStrategyEventDeck, ID = IDs.Cards.WisdomOfElrond, Description = "#8;" }
    )
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.FreePeoplesStrategyEventDeck, ID = IDs.Cards.RidersOfTheoden, Description = "#16;" }
    )
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.FreePeoplesStrategyEventDeck, ID = IDs.Cards.ThranduilsArchers, Description = "#24;" }
    )
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.ShadowStrategyEventDeck, ID = IDs.Cards.ReturnToValinor, Description = "#1;" }
    )
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.ShadowStrategyEventDeck, ID = IDs.Cards.DenethorsFolly, Description = "#3;" }
    )
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.ShadowStrategyEventDeck, ID = IDs.Cards.ThreatsAndPromises, Description = "#5;" }
    )
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.ShadowStrategyEventDeck, ID = IDs.Cards.Stormcrow, Description = "#6;" }
    )
    Global.call(
        "RemoveObjectFromGame",
        { BagID = IDs.ShadowStrategyEventDeck, ID = IDs.Cards.TheKingIsRevealed, Description = "#18;" }
    )

    -- If The Fate of Erebor is used then do not swap 2 of the cards (King Brands Men and Dain Ironfoot's Guard)
    if TheFateOfErebor then
        --remove the new cards, we will keep old ones
        Global.call("RemoveObjectFromGame", { BagID = IDs.KoME.FreeStrategy, ID = IDs.Cards.KingBrandsMenKoME, Description = "#19;" })
        Global.call(
            "RemoveObjectFromGame",
            { BagID = IDs.KoME.FreeStrategy, ID = IDs.Cards.DainIronfootsGuardKoME, Description = "#22;" }
        )
    else
        --remove the 2 base cards, they will be replaced with the KoME new cards
        Global.call(
            "RemoveObjectFromGame",
            { BagID = IDs.FreePeoplesStrategyEventDeck, ID = IDs.Cards.KingBrandsMen, Description = "#19;" }
        )
        Global.call(
            "RemoveObjectFromGame",
            { BagID = IDs.FreePeoplesStrategyEventDeck, ID = IDs.Cards.DainIronfootsGuard, Description = "#22;" }
        )
    end

    --Add New Event Cards
    mergeEventDecks({
        { IDs.ShadowCharacterEventDeck, IDs.KoME.ShadowCharacter },
        { IDs.ShadowStrategyEventDeck, IDs.KoME.ShadowStrategy },
        { IDs.FreePeoplesCharacterEventDeck, IDs.KoME.FreeCharacter },
        { IDs.FreePeoplesStrategyEventDeck, IDs.KoME.FreeStrategy }
    })
end

function SetupTreebeardVersion()
    log("SetupTreebeardVersion")
    local idPromoRevised = "3d93f2"
    local idWarriorsRevised = "d7264c"

    local graveBag = getObjectFromGUID(GraveBagId)
    local treebeardInGame = WarriorsOfMiddleEarth or AddTreebeardPromo

    if not treebeardInGame then
        graveBag.putObject(getObjectFromGUID(idPromoRevised))
        return
    end

    -- character card
    local inGameCardId = ""
    local removeCardId = ""
    if WarriorsOfMiddleEarth then
        inGameCardId = idWarriorsRevised
        removeCardId = idPromoRevised
    elseif AddTreebeardPromo then
        inGameCardId = idPromoRevised
    end

    local treebeardCard = getObjectFromGUID(inGameCardId)
    treebeardCard.setPosition({ -13.5, 0.97, 33 }, false, false)
    treebeardCard.setRotation({ 0, 0, 180 }, false, false)

    if removeCardId ~= "" then
        graveBag.putObject(getObjectFromGUID(removeCardId))
    end

    -- miniature
    SpawnTreebeard()
end

-- Display only. CompanionNames must still match the cards in the bag.
local companionCaptions = {
    ["Gandalf the Grey: The Grey Wanderer"] = --[[ui:setup.gandalf]]"Gandalf the Grey: The Grey Wanderer",
    ["Gandalf the Grey: Keeper of Narya*"] = --[[ui:setup.narya]]"Gandalf the Grey: Keeper of Narya*",
    ["Strider: Ranger of the North"] = --[[ui:setup.strider]]"Strider: Ranger of the North",
    ["Strider: Dunadan*"] = --[[ui:setup.dunadan]]"Strider: Dúnadan*",
    ["Legolas: Son of Thranduil"] = --[[ui:setup.legolas]]"Legolas: Son of Thranduil",
    ["Legolas: Elven Prince*"] = --[[ui:setup.prince]]"Legolas: Elven Prince*",
    ["Gimli: Son of Gloin"] = --[[ui:setup.gimli]]"Gimli: Son of Gloin",
    ["Gimli: Dwarven Lord*"] = --[[ui:setup.lord]]"Gimli: Dwarven Lord*",
    ["Boromir: Son of Denethor"] = --[[ui:setup.boromir]]"Boromir: Son of Denethor",
    ["Boromir: Captain General of Gondor*"] = --[[ui:setup.captain]]"Boromir: Captain General of Gondor*",
    ["Peregrin Took: Hobbit Companion"] = --[[ui:setup.peregrin]]"Peregrin Took: Hobbit Companion",
    ["Peregrin: Hobbit of the Shire*"] = --[[ui:setup.peregrinShire]]"Peregrin: Hobbit of the Shire*",
    ["Meriadoc Brandybuck: Hobbit Companion"] = --[[ui:setup.meriadoc]]"Meriadoc Brandybuck: Hobbit Companion",
    ["Meriadoc: Hobbit of the Shire*"] = --[[ui:setup.meriadocShire]]"Meriadoc: Hobbit of the Shire*",
}

local function companionCaption(name)
    return companionCaptions[name] or name
end

function CreateAlternateCompanionMenu()
    self.clearButtons()

    if TheBreakingOfTheFellowship then
        NextStep = StepType.SetupCompanions
        Step = StepType.Empty
        return
    end

    --secretly choose alternate companions
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:setup.companions]]"Choose Alternate Companions:",
            position = { 0, 0.1, -1.45 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 0.3, 0.3, 1 }
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:setup.companionsWait]]"Free Peoples Player\nis secretly choosing\nAlternate Companions",
            position = { 0, -0.1, -0 },
            rotation = { 180, 180, 0 },
            width = 0,
            height = 0,
            font_size = 150,
            font_color = { 1, 1, 1 }
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[text:setup.currentGuide]]"Fellowship Guide: " .. companionCaption(CompanionNames[1])--[[/text]],
            position = { 0, 0.1, -1.2 },
            width = 0,
            height = 0,
            font_size = 75,
            font_color = { 1, 1, 0 }
        }
    )
    self.createButton(
        {
            click_function = "ToggleGandalfStrider",
            function_owner = self,
            label = companionCaption(CompanionNames[2]),
            position = { 0, 0.1, -0.9 },
            width = 1800,
            height = 150,
            color = Colors.White,
            font_size = 75,
            tooltip = --[[ui:setup.change]]"Click to change."
        }
    )
    self.createButton(
        {
            click_function = "ToggleLegolas",
            function_owner = self,
            label = companionCaption(CompanionNames[3]),
            position = { 0, 0.1, -0.6 },
            width = 1800,
            height = 150,
            color = Colors.White,
            font_size = 75,
            tooltip = --[[ui:setup.change]]"Click to change."
        }
    )
    self.createButton(
        {
            click_function = "ToggleGimli",
            function_owner = self,
            label = companionCaption(CompanionNames[4]),
            position = { 0, 0.1, -0.3 },
            width = 1800,
            height = 150,
            color = Colors.White,
            font_size = 75,
            tooltip = --[[ui:setup.change]]"Click to change."
        }
    )
    self.createButton(
        {
            click_function = "ToggleBoromir",
            function_owner = self,
            label = companionCaption(CompanionNames[5]),
            position = { 0, 0.1, 0 },
            width = 1800,
            height = 150,
            color = Colors.White,
            font_size = 75,
            tooltip = --[[ui:setup.change]]"Click to change."
        }
    )
    self.createButton(
        {
            click_function = "TogglePeregrin",
            function_owner = self,
            label = companionCaption(CompanionNames[6]),
            position = { 0, 0.1, 0.3 },
            width = 1800,
            height = 150,
            color = Colors.White,
            font_size = 75,
            tooltip = --[[ui:setup.change]]"Click to change."
        }
    )
    self.createButton(
        {
            click_function = "ToggleMeriadoc",
            function_owner = self,
            label = companionCaption(CompanionNames[7]),
            position = { 0, 0.1, 0.6 },
            width = 1800,
            height = 150,
            color = Colors.White,
            font_size = 75,
            tooltip = --[[ui:setup.change]]"Click to change."
        }
    )
    self.createButton(
        {
            click_function = "Continue",
            function_owner = self,
            label = --[[ui:setup.next]]"Continue",
            position = { 0, 0.1, 1.2 },
            width = 1800,
            height = 200,
            color = Colors.White,
            font_size = 100
        }
    )
    self.createButton(
        {
            click_function = "Nothing",
            function_owner = self,
            label = --[[ui:setup.legend]]"* Lords of Middle Earth Expansion Character.",
            position = { 0, 0.1, 0.9 },
            width = 0,
            height = 0,
            font_size = 50,
            font_color = { 1, 1, 0 }
        }
    )


    function ToggleGandalfStrider()
        if CompanionNames[2] == "Gandalf the Grey: The Grey Wanderer" then
            CompanionNames[2] = "Gandalf the Grey: Keeper of Narya*"
        elseif CompanionNames[2] == "Gandalf the Grey: Keeper of Narya*" then
            CompanionNames[2] = "Gandalf the Grey: The Grey Wanderer"
        elseif CompanionNames[2] == "Strider: Ranger of the North" then
            CompanionNames[2] = "Strider: Dunadan*"
        else
            CompanionNames[2] = "Strider: Ranger of the North"
        end

        NextStep = StepType.AlternateCompanionsMenu
        Step = StepType.Empty
    end

    function ToggleLegolas()
        if CompanionNames[3] == "Legolas: Son of Thranduil" then
            CompanionNames[3] = "Legolas: Elven Prince*"
        else
            CompanionNames[3] = "Legolas: Son of Thranduil"
        end

        NextStep = StepType.AlternateCompanionsMenu
        Step = StepType.Empty
    end

    function ToggleGimli()
        if CompanionNames[4] == "Gimli: Son of Gloin" then
            CompanionNames[4] = "Gimli: Dwarven Lord*"
        else
            CompanionNames[4] = "Gimli: Son of Gloin"
        end

        NextStep = StepType.AlternateCompanionsMenu
        Step = StepType.Empty
    end

    function ToggleBoromir()
        if CompanionNames[5] == "Boromir: Son of Denethor" then
            CompanionNames[5] = "Boromir: Captain General of Gondor*"
        else
            CompanionNames[5] = "Boromir: Son of Denethor"
        end

        NextStep = StepType.AlternateCompanionsMenu
        Step = StepType.Empty
    end

    function TogglePeregrin()
        if CompanionNames[6] == "Peregrin Took: Hobbit Companion" then
            CompanionNames[6] = "Peregrin: Hobbit of the Shire*"
        else
            CompanionNames[6] = "Peregrin Took: Hobbit Companion"
        end

        NextStep = StepType.AlternateCompanionsMenu
        Step = StepType.Empty
    end

    function ToggleMeriadoc()
        if CompanionNames[7] == "Meriadoc Brandybuck: Hobbit Companion" then
            CompanionNames[7] = "Meriadoc: Hobbit of the Shire*"
        else
            CompanionNames[7] = "Meriadoc Brandybuck: Hobbit Companion"
        end

        NextStep = StepType.AlternateCompanionsMenu
        Step = StepType.Empty
    end

    function Continue()
        self.clearButtons()
        --strip off asterisk from names if any
        for C = 1, #CompanionNames do
            CompanionNames[C] = string.gsub(CompanionNames[C], "*", "")
        end

        MoveGamePanel("All")
        NextStep = StepType.SetupCompanions
        Step = StepType.Empty
    end
end

local function characterRole(obj, ids)
    local guid = obj.getGUID()
    if guid == ids.CompanionTokens.GandalfTheWhite then return "GandalfTheWhite" end
    if guid == ids.CompanionTokens.Aragorn then return "Aragorn" end
    if guid == ids.CompanionTokens.Smeagol then return "Smeagol" end
    return ids.TemplateRoles[guid] or obj.getDescription():match("Role:(%w+);")
end

function SetupCompanionsStep()
    ShowInformationText(--[[ui:setup.forming]]"Setting up the Fellowship")
    local IDs = Global.call("GetIDs")
    local graveBag = getObjectFromGUID(GraveBagId)
    local cards = {}
    for _, obj in pairs(getAllObjects()) do
        if obj.type == "Card" and string.find(obj.getDescription(), "Companion;") and
            obj.getGUID() ~= IDs.Cards.Gollum and obj.getGUID() ~= IDs.Cards.Smeagol then
            for index, name in ipairs(CompanionNames) do
                if IDs.CompanionOptions[obj.getGUID()] == name then
                    IDs.CompanionCards[index] = obj.getGUID()
                    break
                end
            end
            obj.setRotation({ 0, 0, 180 })
            table.insert(cards, obj)
        end
    end

    coroutine.yield(0)
    for _, card in ipairs(cards) do
        graveBag.putObject(card)
    end

    -- A card can leave the table before the bag can return it by GUID.
    local pending = {}
    for _, guid in ipairs(IDs.CompanionCards) do pending[guid] = true end
    for _ = 1, setupTimeoutFrames do
        coroutine.yield(0)
        for _, item in ipairs(graveBag.getObjects()) do pending[item.guid] = nil end
        if not next(pending) then break end
    end
    if next(pending) then
        ShowInformationText(--[[text:setup.missing]]"Missing Fellowship card: " .. next(pending)--[[/text]])
        return
    end

    --pull back out companion cards face down and place them on the board
    for C = 2, #IDs.CompanionCards do
        coroutine.yield(0)
        local CardObj =
            getObjectFromGUID(GraveBagId).takeObject(
                {
                    smooth = true,
                    guid = IDs.CompanionCards[C],
                    rotation = { 0, 180, 180 },
                    position = { 32.9, 3 - 0.2 * C, 20.15 }
                }
            )
        --ring-bearers?
        if CardObj.getGUID() == IDs.Cards.RingBearers then
            coroutine.yield(0)
            CardObj.setRotation({ 0, 180, 0 })
            CardObj.setPosition({ 32.9, 0.97, 20.15 })
            CardObj.setLock(true)
        else
            CardObj.setDescription(CardObj.getDescription() .. "Fellowship;")
        end
    end

    coroutine.yield(0)
    --drop guide on top of the stack face up
    local CardObj =
        getObjectFromGUID(GraveBagId).takeObject(
            { smooth = true, guid = IDs.CompanionCards[1], rotation = { 0, 180, 0 }, position = { 32.9, 9, 20.15 } }
        )
    coroutine.yield(0)
    CardObj.setDescription(CardObj.getDescription() .. "Fellowship;")

    --wait for fellowship guide card to exist
    repeat
        coroutine.yield(0)
    until getObjectFromGUID(IDs.CompanionCards[1]) ~= nil

    Global.call("PlaySound", { ID = 1 })

    --wait for fellowship guide card to reach their destination before continuing
    local Done = false
    repeat
        coroutine.yield(0)
        if getObjectFromGUID(IDs.CompanionCards[1]) ~= nil then
            Done =
                getObjectFromGUID(IDs.CompanionCards[1]).getPosition().x >= 32.8 and
                getObjectFromGUID(IDs.CompanionCards[1]).getPosition().y <= 1.2 and
                getObjectFromGUID(IDs.CompanionCards[1]).getPosition().z >= 20.1
        else --card must have merged into deck
            Done = true
        end
    until Done

    Global.call("FellowshipMenu")
    NextStep = StepType.SetupCompleteMenu

    if CompactMode then
        broadcastToAll(--[[ui:setup.compact]]"Compact Mode 1v1:\nPlacing Players next to each other")
        VersusMode = VersusType.OneVersusOne
        --update stored locations
        Spots.ShadowDiceBox = Spots.CompactShadowUsedDice
        Spots.FreePeoplesDiceBox = Spots.CompactFreePeoplesUsedDice
        --relocate Blue hand
        coroutine.yield(0)
        Global.call("MoveObject",
            { ID = "63b83a", Position = { -25, 3, -57 }, Rotation = { 0, 0, 0 }, Smooth = false })
        --blue hand
        --swap blue to green, then back to move player to the correct spot
        coroutine.yield(0)
        Player["Blue"].changeColor("Green")
        coroutine.yield(0)
        Player["Green"].changeColor("Blue")
        -- Move the combat and hunt panels.
        Global.call(
            "MoveObject",
            { ID = "92a611", Position = { -1.9, 1.01, -21.5 }, Rotation = { 0, 0, 0 }, Smooth = false }
        )
        Global.call(
            "MoveObject",
            { ID = "4b6f4c", Position = { -23.7, 1.01, -14.2 }, Rotation = { 0, 0, 0 }, Smooth = false }
        )
        local cardsByID = IDs.Cards
        --move shadow objects first
        for O, Obj in pairs(getAllObjects()) do
            --what side is it on?
            if string.find(Obj.getDescription(), "Shadow;") ~= nil then
                --which object type is it?
                if string.find(Obj.getDescription(), "Dice;Action;Shadow;1of10;") ~= nil then
                    Obj.setPosition(Spots.CompactShadowDiceLine[1])
                elseif string.find(Obj.getDescription(), "Dice;Action;Shadow;2of10;") ~= nil then
                    Obj.setPosition(Spots.CompactShadowDiceLine[2])
                elseif string.find(Obj.getDescription(), "Dice;Action;Shadow;3of10;") ~= nil then
                    Obj.setPosition(Spots.CompactShadowDiceLine[3])
                elseif string.find(Obj.getDescription(), "Dice;Action;Shadow;4of10;") ~= nil then
                    Obj.setPosition(Spots.CompactShadowDiceLine[4])
                elseif string.find(Obj.getDescription(), "Dice;Action;Shadow;5of10;") ~= nil then
                    Obj.setPosition(Spots.CompactShadowDiceLine[5])
                elseif string.find(Obj.getDescription(), "Dice;Action;Shadow;6of10;") ~= nil then
                    Obj.setPosition(Spots.CompactShadowDiceLine[6])
                elseif string.find(Obj.getDescription(), "Dice;Action;Shadow;7of10;") ~= nil then
                    Obj.setPosition(Spots.CompactShadowDiceLine[7])
                end
            end
        end

        coroutine.yield(0)
        --move FP objects second
        for O, Obj in pairs(getAllObjects()) do
            local role = characterRole(Obj, IDs)
            --what side is it on?
            if string.find(Obj.getDescription(), "FreePeoples;") ~= nil then
                --which object type is it?
                if
                    (Obj.type == "Tile" and string.find(Obj.getDescription(), "FactionCard;") ~= nil) or
                    (Obj.type == "Figurine" and string.find(Obj.getDescription(), "Faction;") ~= nil) or
                    string.find(Obj.getDescription(), "Faction;2D;") ~= nil or
                    string.find(Obj.getDescription(), "Faction;3D;") ~= nil
                then
                    Global.call(
                        "MoveObject",
                        {
                            ID = Obj.getGUID(),
                            Position = { Obj.getPosition().x - 5, Obj.getPosition().y, -Obj.getPosition().z },
                            Rotation = { 0, 180, 0 },
                            Smooth = false
                        }
                    )
                    coroutine.yield(0)
                elseif Obj.getDescription() == "DeckSpot;CallToBattle;FreePeoples;WoME;" then
                    Global.call(
                        "MoveObject",
                        { ID = Obj.getGUID(), Position = { -3, 0.95, -45 }, Rotation = { 0, 180, 0 }, Smooth = false }
                    )
                elseif Obj.getDescription() == "Deck;CallToBattle;FreePeoples;WoME;" then
                    Global.call(
                        "MoveObject",
                        { ID = Obj.getGUID(), Position = { -3, 3, -45 }, Rotation = { 0, 180, 180 }, Smooth = false }
                    )
                elseif diceRole(Obj) == "FreePeoplesFaction" then
                    Global.call("MoveObject", { ID = Obj.getGUID(), Position = { -8, 1.6, -41.5 }, Smooth = false })
                    coroutine.yield(0)
                elseif
                    Obj.getGUID() == cardsByID.White or Obj.getGUID() == cardsByID.Aragorn or
                    (Obj.getGUID() == cardsByID.Gollum and not TheBreakingOfTheFellowship) or
                    Obj.getGUID() == cardsByID.Galadriel or Obj.getGUID() == cardsByID.Elrond or
                    Obj.getGUID() == cardsByID.Smeagol or Obj.getGUID() == cardsByID.Treebeard or
                    Obj.getGUID() == cardsByID.TreebeardWoME or
                    (Obj.type ~= "Card" and (
                    (role == "GandalfTheWhite" and
                        (not TheBreakingOfTheFellowship or Obj.type ~= "Figurine")) or
                    role == "Aragorn" or
                    (role == "Gollum" and not TheBreakingOfTheFellowship) or
                    string.find(Obj.getDescription(), "Dice;Action;FreePeoples;5of6;") ~= nil or
                    string.find(Obj.getDescription(), "Dice;Action;FreePeoples;6of6;") ~= nil or
                    role == "LadyGaladriel" or
                    role == "LordElrond" or
                    role == "Smeagol" or
                    diceRole(Obj) == "Vilya" or
                    diceRole(Obj) == "Nenya" or
                    role == "TreeBeard" or
                    IDs.HuntTiles[Obj.getGUID()] == "Smeagol"))
                then
                    Global.call(
                        "MoveObject",
                        {
                            ID = Obj.getGUID(),
                            Position = { Obj.getPosition().x - 33, Obj.getPosition().y, -Obj.getPosition().z },
                            Rotation = { Obj.getRotation().x, 180, Obj.getRotation().z },
                            Smooth = false
                        }
                    )
                    coroutine.yield(0)
                elseif diceRole(Obj) == "Narya" then
                    Global.call("MoveObject", { ID = Obj.getGUID(), Position = { -44.5, 1.6, -39 }, Smooth = false })
                elseif string.find(Obj.getDescription(), "Dice;Action;FreePeoples;1of6;") ~= nil then
                    Global.call(
                        "MoveObject",
                        { ID = Obj.getGUID(), Position = Spots.CompactFreePeoplesDiceLine[1], Smooth = false }
                    )
                elseif string.find(Obj.getDescription(), "Dice;Action;FreePeoples;2of6;") ~= nil then
                    Global.call(
                        "MoveObject",
                        { ID = Obj.getGUID(), Position = Spots.CompactFreePeoplesDiceLine[2], Smooth = false }
                    )
                elseif string.find(Obj.getDescription(), "Dice;Action;FreePeoples;3of6;") ~= nil then
                    Global.call(
                        "MoveObject",
                        { ID = Obj.getGUID(), Position = Spots.CompactFreePeoplesDiceLine[3], Smooth = false }
                    )
                elseif string.find(Obj.getDescription(), "Dice;Action;FreePeoples;4of6;") ~= nil then
                    Global.call(
                        "MoveObject",
                        { ID = Obj.getGUID(), Position = Spots.CompactFreePeoplesDiceLine[4], Smooth = false }
                    )
                elseif diceRole(Obj) == "FreePeoplesRuler" then
                    Global.call("MoveObject", { ID = Obj.getGUID(), Position = { -47.5, 1.6, -39 }, Smooth = false })
                elseif
                    Obj.type == "Card" and
                    string.find(Obj.getDescription(), "Card;Character;Ruler;Sovereign:")
                then
                    Global.call(
                        "MoveObject",
                        {
                            ID = Obj.getGUID(),
                            Position = { Obj.getPosition().x - 9.5, Obj.getPosition().y, -Obj.getPosition().z + 12 },
                            Rotation = { Obj.getRotation().x, 180, Obj.getRotation().z },
                            Smooth = false
                        }
                    )
                end
            elseif Obj.getDescription() == "Token;Ruler;KoME;" then
                Global.call(
                    "MoveObject",
                    {
                        ID = Obj.getGUID(),
                        Position = { Obj.getPosition().x - 9.5, Obj.getPosition().y, -Obj.getPosition().z + 0.4 },
                        Rotation = { 0, 90, 0 },
                        Smooth = false
                    }
                )
            elseif Obj.type == "Card" and string.find(Obj.getDescription(), "Card;Ruler;Corrupted;") ~= nil then
                Global.call(
                    "MoveObject",
                    {
                        ID = Obj.getGUID(),
                        Position = { Obj.getPosition().x - 41.5, Obj.getPosition().y, Obj.getPosition().z },
                        Rotation = Obj.getRotation(),
                        Smooth = false
                    }
                )
            end
        end

        Global.call("MoveObject", { ID = "9a56a5", Position = { 58, 1.57, -60 }, Smooth = false })
        --Red Action Dice Box.
        Global.call("MoveObject", { ID = "46d2fc", Position = { -58, 1.57, -60 }, Smooth = false })
        --Red Action Dice Box.
        --relocate used dice areas
        Global.call(
            "MoveObject",
            { ID = "028249", Position = { -5.1, 0.95, -32.75 }, Rotation = { 0, 180, 0 }, Smooth = false }
        )
        --blue area
        Global.call(
            "MoveObject",
            { ID = "75024a", Position = { 9.9, 0.95, -31.81 }, Rotation = { 0, 180, 0 }, Smooth = false }
        )
        --blue area
        Global.call(
            "MoveObject",
            { ID = "9a38bc", Position = { 4.3, 0.95, -32.75 }, Rotation = { 0, 180, 0 }, Smooth = false }
        )
        --red area
        Global.call(
            "MoveObject",
            { ID = "2916b7", Position = { -10.72, 0.95, -31.81 }, Rotation = { 0, 180, 0 }, Smooth = false }
        )
        --red area
        Global.call(
            "MoveObject",
            { ID = "dcf102", Position = { -10.72, 0.95, -36.48 }, Rotation = { 0, 180, 0 }, Smooth = false }
        )
        --blue area
        --remove certain components
        Global.call("RemoveObjectFromGame", { ID = "471b96" })
        Global.call("RemoveObjectFromGame", { ID = "28f260" })
        --re-move combat dice panels (they seem to get lag/stuck in certain games)
        for I = 1, 30 do
            coroutine.yield(0)
        end

        if getObjectFromGUID("92a611") ~= nil then
            getObjectFromGUID("92a611").setPosition({ -1.9, 1.01, -21.5 })
        end

        if getObjectFromGUID("92a611") ~= nil then
            getObjectFromGUID("92a611").setRotation({ 0, 0, 0 })
        end

        if getObjectFromGUID("4b6f4c") ~= nil then
            getObjectFromGUID("4b6f4c").setPosition({ -23.7, 1.01, -14.2 })
        end

        if getObjectFromGUID("4b6f4c") ~= nil then
            getObjectFromGUID("4b6f4c").setRotation({ 0, 0, 0 })
        end
    end

    if TheBreakingOfTheFellowship then
        -- UpdateFlags runs later, when the setup menu opens.
        Global.call("SetupBreakingOfTheFellowship", { LoME = LordsOfMiddleEarth, WoME = WarriorsOfMiddleEarth, KoME = KingsOfMiddleEarth })
    else
        Step = StepType.Empty
    end
end

function GatherActionDiceCoroutine()
    local IDs = Global.call("GetIDs")
    local FR = 180 --FPP Dice Y orientation.
    local SR = 0 --SP Dice Y orientation

    if CompactMode then
        FR = FR + 180
    end

    Global.call("DetectGuide")
    guideID = Global.getVar("Guide")
    --Remove any dice in the Dice Box and Used ActionDice areas, then place them in a staging (out) area
    local DiceIndex = 0
    ShadowHuntDiceCount = 0
    recoveredMovementDice = 0
    --scan shadow used dice area for action dice
    for O, Obj in pairs(
        Physics.cast(
            {
                origin = getObjectFromGUID(IDs.ShadowUsedDiceArea).getPosition(),
                direction = { 0, 1, 0 },
                type = 3,
                size = { 9, 5, 9 },
                orientation = { 0, 0, 0 },
                max_distance = 0,
                debug = false
            }
        )
    ) do
        if DiceIndex < #Spots.ShadowDiceOut and string.find(Obj.hit_object.getDescription(), "Dice;") ~= nil then
            --does the dice have a remove face and the witch-king is in play?
            if
                string.find(Obj.hit_object.getRotationValue(), "Remove") ~= nil and
                InPlay({ Role = "TheWitchKing", Alternate = "TheWitchKingCotR", Description = "Minion;" })
            then
                --then eliminate the die
                printToAll(
                    --[[text:turn.removeKing]]"Removing " ..
                    Obj.hit_object.getName() ..
                    " from the game. (The Witch-King is in play, and a [Remove](*) was rolled and chosen."--[[/text]]
                )
                getObjectFromGUID(GraveBagId).putObject(Obj.hit_object)
            elseif
                InPlay({ Role = "TheWitchKing", Description = "Minion;" }) and
                Obj.hit_object.getGUID() == IDs.GothmogDice
            then
                getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID(IDs.GothmogDice))
                broadcastToAll(
                    --[[ui:turn.gothmog]]"The Witch-King: The Black Captain has entered play.  Gothmog's die has been eliminated."
                )
            else
                --stage the dice to the outer area
                DiceIndex = DiceIndex + 1
                Obj.hit_object.setPositionSmooth(Spots.ShadowDiceOut[DiceIndex], false, true)
                Obj.hit_object.setRotation({ 0, SR, 0 })
            end
        end
    end

    coroutine.yield(0)
    --scan huntbox for shadow action dice
    for O, Obj in pairs(
        Physics.cast(
            {
                origin = { -31.66, 1.02, -20.80 },
                direction = { 0, 1, 0 },
                type = 3,
                size = { 9, 5, 7 },
                orientation = { 0, 0, 0 },
                max_distance = 0,
                debug = false
            }
        )
    ) do
        if
            DiceIndex < #Spots.ShadowDiceOut and string.find(Obj.hit_object.getDescription(), "Dice;") ~= nil and
            string.find(Obj.hit_object.getDescription(), "Shadow;") ~= nil
        then
            --does the dice have a remove face and the witch-king is in play?
            if
                string.find(Obj.hit_object.getRotationValue(), "Remove") ~= nil and
                InPlay({ Role = "TheWitchKing", Alternate = "TheWitchKingCotR", Description = "Minion;" })
            then
                --then eliminate the die
                printToAll(
                    --[[text:turn.removeKing]]"Removing " ..
                    Obj.hit_object.getName() ..
                    " from the game. (The Witch-King is in play, and a [Remove](*) was rolled and chosen."--[[/text]]
                )
                getObjectFromGUID(GraveBagId).putObject(Obj.hit_object)
            elseif
                InPlay({ Role = "TheWitchKing", Description = "Minion;" }) and
                Obj.hit_object.getGUID() == IDs.GothmogDice
            then
                getObjectFromGUID(GraveBagId).putObject(getObjectFromGUID(IDs.GothmogDice))
                broadcastToAll(
                    --[[ui:turn.gothmog]]"The Witch-King: The Black Captain has entered play.  Gothmog's die has been eliminated."
                )
            end

            --stage the dice to the outer area
            DiceIndex = DiceIndex + 1
            ShadowHuntDiceCount = ShadowHuntDiceCount + 1
            Obj.hit_object.setPositionSmooth(Spots.ShadowDiceOut[DiceIndex], false, true)
            Obj.hit_object.setRotation({ 0, SR, 0 })
        end
    end

    coroutine.yield(0)
    --scan board for any remaining shadow action dice
    for _, Obj in pairs(getAllObjects()) do
        if Obj.getPosition().z >= -25 and Obj.getPosition().z <= 25 then
            if Obj.getPosition().x >= -37 and Obj.getPosition().x <= 37 then
                if string.find(Obj.getDescription(), "Dice;") ~= nil then
                    if
                        DiceIndex < #Spots.ShadowDiceOut and
                        (string.find(Obj.getDescription(), "Action;") ~= nil or
                            string.find(Obj.getDescription(), "Faction;") ~= nil) and
                        string.find(Obj.getDescription(), "Shadow;") ~= nil
                    then
                        if
                            InPlay({ Role = "TheWitchKing", Description = "Minion;" }) and
                            Obj.getGUID() == IDs.GothmogDice
                        then
                            --do not gather gothmog when the black captain is in play
                        else
                            DiceIndex = DiceIndex + 1
                            Obj.setPositionSmooth(Spots.ShadowDiceOut[DiceIndex], false, true)
                            Obj.setRotation({ 0, SR, 0 })
                        end
                    end
                end
            end
        end
    end

    coroutine.yield(0)
    if CompactMode then
        --scan Compact dice line dice box for shadow action dice
        for O, Obj in pairs(
            Physics.cast(
                {
                    origin = { 0, 1, -26 },
                    direction = { 0, 1, 0 },
                    type = 3,
                    size = { 27, 3, 3 },
                    orientation = { 0, 0, 0 },
                    max_distance = 0,
                    debug = false
                }
            )
        ) do
            if string.find(Obj.hit_object.getDescription(), "Dice;") ~= nil then
                if
                    DiceIndex < #Spots.ShadowDiceOut and
                    (string.find(Obj.hit_object.getDescription(), "Action;") ~= nil or
                        string.find(Obj.hit_object.getDescription(), "Faction;") ~= nil) and
                    string.find(Obj.hit_object.getDescription(), "Shadow;") ~= nil
                then
                    if
                        InPlay({ Role = "TheWitchKing", Description = "Minion;" }) and
                        Obj.hit_object.getGUID() == IDs.GothmogDice
                    then
                        --do not gather gothmog when the black captain is in play
                    else
                        DiceIndex = DiceIndex + 1
                        Obj.hit_object.setPositionSmooth(Spots.ShadowDiceOut[DiceIndex], false, true)
                        Obj.hit_object.setRotation({ 0, SR, 0 })
                    end
                end
            end
        end

        coroutine.yield(0)
    end

    --scan shadow dice box for action dice
    for O, Obj in pairs(
        Physics.cast(
            {
                origin = getObjectFromGUID(IDs.ShadowDiceBox).getPosition(),
                direction = { 0, 1, 0 },
                type = 3,
                size = { 10, 5, 13 },
                orientation = { 0, 0, 0 },
                max_distance = 0,
                debug = true
            }
        )
    ) do
        if DiceIndex < #Spots.ShadowDiceOut and string.find(Obj.hit_object.getDescription(), "Dice;") ~= nil then
            if
                InPlay({ Role = "TheWitchKing", Description = "Minion;" }) and
                Obj.hit_object.getGUID() == IDs.GothmogDice
            then
                --do not gather gothmog when the black captain is in play
            else
                DiceIndex = DiceIndex + 1
                Obj.hit_object.setPositionSmooth(Spots.ShadowDiceOut[DiceIndex], false, true)
                Obj.hit_object.setRotation({ 0, SR, 0 })
            end
        end
    end

    coroutine.yield(0)
    --scan free peoples used dice area for action dice
    DiceIndex = 0

    for O, Obj in pairs(
        Physics.cast(
            {
                origin = getObjectFromGUID(IDs.FreePeoplesUsedDiceArea).getPosition(),
                direction = { 0, 1, 0 },
                type = 3,
                size = { 9, 5, 9 },
                orientation = { 0, 0, 0 },
                max_distance = 0,
                debug = false
            }
        )
    ) do
        if DiceIndex < #Spots.FreePeoplesDiceOut and string.find(Obj.hit_object.getDescription(), "Dice;") ~= nil then
            --does the dice have a remove face and gandalf the white is in play?
            if
                string.find(Obj.hit_object.getRotationValue(), "Remove") ~= nil and
                InPlay({ Role = "GandalfTheWhite", Description = "Character;" })
            then
                --then eliminate the die
                printToAll(
                    --[[text:turn.removeGandalf]]"Removing " ..
                    Obj.hit_object.getName() ..
                    " from the game. (Gandalf the White is in play, and a [Remove](*) was rolled and chosen."--[[/text]]
                )
                getObjectFromGUID(GraveBagId).putObject(Obj.hit_object)
            else
                --stage the dice to the outer area
                DiceIndex = DiceIndex + 1
                Obj.hit_object.setPositionSmooth(Spots.FreePeoplesDiceOut[DiceIndex], false, true)
                Obj.hit_object.setRotation({ 0, FR, 0 })
            end
        end
    end

    coroutine.yield(0)
    --scan free peoples dice box for action dice
    for _, Obj in pairs(
        Physics.cast(
            {
                origin = getObjectFromGUID(IDs.FreePeoplesDiceBox).getPosition(),
                direction = { 0, 1, 0 },
                type = 3,
                size = { 10, 5, 13 },
                orientation = { 0, 0, 0 },
                max_distance = 0,
                debug = false
            }
        )
    ) do
        if DiceIndex < #Spots.FreePeoplesDiceOut and string.find(Obj.hit_object.getDescription(), "Dice;") ~= nil then
            --stage the dice to the outer area
            DiceIndex = DiceIndex + 1
            Obj.hit_object.setPositionSmooth(Spots.FreePeoplesDiceOut[DiceIndex], false, true)
            Obj.hit_object.setRotation({ 0, FR, 0 })
        end
    end

    coroutine.yield(0)
    --scan huntbox for free peoples action dice
    for _, Obj in pairs(
        Physics.cast(
            {
                origin = { -31.66, 1.02, -20.80 },
                direction = { 0, 1, 0 },
                type = 3,
                size = { 9, 5, 7 },
                orientation = { 0, 0, 0 },
                max_distance = 0,
                debug = false
            }
        )
    ) do
        if
            DiceIndex < #Spots.FreePeoplesDiceOut and string.find(Obj.hit_object.getDescription(), "Dice;") ~= nil and
            string.find(Obj.hit_object.getDescription(), "FreePeoples;") ~= nil
        then
            -- Keeper Eyes contribute to the Hunt, but never represent movement (LoME pp. 7–11).
            local face = tostring(Obj.hit_object.getRotationValue())
            if not face:find("Eye", 1, true) then
                recoveredMovementDice = recoveredMovementDice + 1
            end
            if face:find("Remove", 1, true) and
                InPlay({ Role = "GandalfTheWhite", Description = "Character;" })
            then
                printToAll(--[[text:turn.white]]"Removing " .. Obj.hit_object.getName() .. " from the game. (Gandalf the White is in play.)"--[[/text]])
                getObjectFromGUID(GraveBagId).putObject(Obj.hit_object)
            else
                DiceIndex = DiceIndex + 1
                Obj.hit_object.setPositionSmooth(Spots.FreePeoplesDiceOut[DiceIndex], false, true)
                Obj.hit_object.setRotation({ 0, FR, 0 })
            end
        end
    end

    coroutine.yield(0)
    --scan board for any remaining FP action dice
    for _, Obj in pairs(getAllObjects()) do
        if Obj.getPosition().z >= -25 and Obj.getPosition().z <= 25 then
            if Obj.getPosition().x >= -37 and Obj.getPosition().x <= 37 then
                if string.find(Obj.getDescription(), "Dice;") ~= nil then
                    if
                        DiceIndex < #Spots.FreePeoplesDiceOut and
                        (string.find(Obj.getDescription(), "Action;") ~= nil or
                            string.find(Obj.getDescription(), "Faction;") ~= nil) and
                        string.find(Obj.getDescription(), "FreePeoples;") ~= nil
                    then
                        DiceIndex = DiceIndex + 1
                        Obj.setPositionSmooth(Spots.FreePeoplesDiceOut[DiceIndex], false, true)
                        Obj.setRotation({ 0, FR, 0 })
                    end
                end
            end
        end
    end

    coroutine.yield(0)
    if CompactMode then
        --scan Compact dice line dice box for FP action dice
        for O, Obj in pairs(
            Physics.cast(
                {
                    origin = { 0, 1, -26 },
                    direction = { 0, 1, 0 },
                    type = 3,
                    size = { 27, 3, 3 },
                    orientation = { 0, 0, 0 },
                    max_distance = 0,
                    debug = false
                }
            )
        ) do
            if string.find(Obj.hit_object.getDescription(), "Dice;") ~= nil then
                if
                    DiceIndex < #Spots.FreePeoplesDiceOut and
                    (string.find(Obj.hit_object.getDescription(), "Action;") ~= nil or
                        string.find(Obj.hit_object.getDescription(), "Faction;") ~= nil) and
                    string.find(Obj.hit_object.getDescription(), "FreePeoples;") ~= nil
                then
                    DiceIndex = DiceIndex + 1
                    Obj.hit_object.setPositionSmooth(Spots.FreePeoplesDiceOut[DiceIndex], false, true)
                    Obj.hit_object.setRotation({ 0, FR, 0 })
                end
            end
        end

        coroutine.yield(0)
    end

    DiceIndex = 0

    --FP gathers 4 base dice
    for I = 1, 4 do
        if getObjectFromGUID(IDs.FreePeoplesActionDice[I]) ~= nil then
            DiceIndex = DiceIndex + 1
            getObjectFromGUID(IDs.FreePeoplesActionDice[I]).setPositionSmooth(
                Spots.FreePeoplesDiceBox[DiceIndex],
                false,
                true
            )
        else
            print(--[[ui:turn.missingFree]]"Uhoh! Can't find Free Peoples Action Dice #" .. I .. "!")
        end
    end

    coroutine.yield(0)
    --FP gathers +1 extra dice if Gandalf the White is in play
    if InPlay({ Role = "GandalfTheWhite", Description = "Character;" }) then
        if getObjectFromGUID(IDs.FreePeoplesActionDice[5]) ~= nil then
            DiceIndex = DiceIndex + 1
            getObjectFromGUID(IDs.FreePeoplesActionDice[5]).setPositionSmooth(
                Spots.FreePeoplesDiceBox[DiceIndex],
                false,
                true
            )
        else
            print(--[[ui:turn.missingGandalf]]"Uhoh! Can't find Free Peoples Action Dice #5 (Gandalf the White)!")
        end
    end
    coroutine.yield(0)
    --FP gathers +1 extra dice if Aragorn is in play
    if InPlay({ Role = "Aragorn", Description = "Character;" }) then
        if getObjectFromGUID(IDs.FreePeoplesActionDice[6]) ~= nil then
            DiceIndex = DiceIndex + 1
            getObjectFromGUID(IDs.FreePeoplesActionDice[6]).setPositionSmooth(
                Spots.FreePeoplesDiceBox[DiceIndex],
                false,
                true
            )
        else
            print(--[[ui:turn.missingAragorn]]"Uhoh! Can't find Free Peoples Action Dice #6 (Aragorn)!")
        end
    end
    coroutine.yield(0)
    -- Basic mode advances Round only. The starting guide needs no previous movement.
    local firstTurn = Turn == 1 or (Turn == 0 and Round == 1)
    local narya = IDs.NaryaDice and getObjectFromGUID(IDs.NaryaDice)
    if narya and guideID == IDs.Cards.Narya and (firstTurn or recoveredMovementDice > 0) then
        DiceIndex = DiceIndex + 1
        narya.setPositionSmooth(Spots.FreePeoplesDiceBox[DiceIndex], false, true)
    end

    coroutine.yield(0)
    --FP add the Nenya dice if lady Galadriel is in play, and dice is not removed from game
    if
        InPlay({ Role = "LadyGaladriel", Description = "Character;" }) and
        getObjectFromGUID(IDs.NenyaDice) ~= nil
    then
        DiceIndex = DiceIndex + 1
        getObjectFromGUID(IDs.NenyaDice).setPositionSmooth(Spots.FreePeoplesDiceBox[DiceIndex], false, true)
    end

    coroutine.yield(0)
    --FP add the Vilya dice if Lord Elrond is in play, and dice is not removed from game
    if
        InPlay({ Role = "LordElrond", Description = "Character;" }) and
        getObjectFromGUID(IDs.VilyaDice) ~= nil
    then
        DiceIndex = DiceIndex + 1
        getObjectFromGUID(IDs.VilyaDice).setPositionSmooth(Spots.FreePeoplesDiceBox[DiceIndex], false, true)
    end

    coroutine.yield(0)
    --FP gathers faction dice if a faction is any FP faction card is flipped over (active)
    if FactionActive({ Faction = "DeadMen" }) or FactionActive({ Faction = "Ents" }) or FactionActive({ Faction = "Eagles" }) then
        if getObjectFromGUID(IDs.FreePeoplesFactionDice) ~= nil then
            DiceIndex = DiceIndex + 1
            getObjectFromGUID(IDs.FreePeoplesFactionDice).setPositionSmooth(
                Spots.FreePeoplesDiceBox[DiceIndex],
                false,
                true
            )
        else
            print(--[[ui:turn.missingFreeFaction]]"Uhoh! Can't find Free Peoples Faction Dice!")
        end
    end

    coroutine.yield(0)
    --FP add the ruler dice if a Awakened Ruler is in play
    if getObjectFromGUID(IDs.FreePeoplesRulerDice) ~= nil and InPlay({ Description = "RulerState:Awakened;" }) then
        DiceIndex = DiceIndex + 1
        getObjectFromGUID(IDs.FreePeoplesRulerDice).setPositionSmooth(Spots.FreePeoplesDiceBox[DiceIndex], false,
            true)
    end

    coroutine.yield(0)
    --Shadow Peoples gathers 7 base dice
    DiceIndex = 0
    for I = 1, 7 do
        if getObjectFromGUID(IDs.ShadowActionDice[I]) ~= nil then
            DiceIndex = DiceIndex + 1
            getObjectFromGUID(IDs.ShadowActionDice[I]).setPositionSmooth(Spots.ShadowDiceBox[DiceIndex])
            getObjectFromGUID(IDs.ShadowActionDice[I]).setRotation({ 0, SR, 0 })
        else
            print(--[[ui:turn.missingShadow]]"Uhoh! Can't find Shadow Action Dice #" .. I .. "!")
        end
    end

    coroutine.yield(0)
    --Shadow add +1 extra dice if Saruman is in play
    if InPlay({ Role = "Saruman", Description = "Minion;" }) then
        if getObjectFromGUID(IDs.ShadowActionDice[8]) ~= nil then
            DiceIndex = DiceIndex + 1
            getObjectFromGUID(IDs.ShadowActionDice[8]).setPositionSmooth(Spots.ShadowDiceBox[DiceIndex], false,
                true)
        else
            print(--[[ui:turn.missingSaruman]]"Uhoh! Can't find Shadow Action Dice #8 (Saruman)!")
        end
    end
    coroutine.yield(0)
    --Shadow add +1 extra dice if a Witch-king minion is in play
    if InPlay({ Role = "TheWitchKing", Alternate = "TheWitchKingCotR", Description = "Minion;" }) then
        if getObjectFromGUID(IDs.ShadowActionDice[9]) ~= nil then
            DiceIndex = DiceIndex + 1
            getObjectFromGUID(IDs.ShadowActionDice[9]).setPositionSmooth(Spots.ShadowDiceBox[DiceIndex], false,
                true)
        else
            print(--[[ui:turn.missingWitchKing]]"Uhoh! Can't find Shadow Action Dice #9 (The Witch-King)!")
        end
    end
    coroutine.yield(0)
    --Shadow add +1 extra dice if a Mouth of Sauron minion is in play
    if InPlay({ Role = "TheMouthOfSauron", Alternate = "TheMouthOfSauronBN", Description = "Minion;" }) then
        if getObjectFromGUID(IDs.ShadowActionDice[10]) ~= nil then
            DiceIndex = DiceIndex + 1
            getObjectFromGUID(IDs.ShadowActionDice[10]).setPositionSmooth(Spots.ShadowDiceBox[DiceIndex], false,
                true)
        else
            print(--[[ui:turn.missingMouth]]"Uhoh! Can't find Shadow Action Dice #10 (The Mouth of Sauron)!")
        end
    end
    coroutine.yield(0)
    --Shadow add Balrog dice if Balrog is in play, and dice is not removed from game
    if
        InPlay({ Role = "TheBalrog", Description = "Minion;" }) and
        getObjectFromGUID(IDs.BalrogDice) ~= nil
    then
        DiceIndex = DiceIndex + 1
        getObjectFromGUID(IDs.BalrogDice).setPositionSmooth(Spots.ShadowDiceBox[DiceIndex], false, true)
    end

    coroutine.yield(0)
    --Shadow add Gothmog dice if Gothmog is in play, and dice is not removed from game
    if
        InPlay({ Role = "Gothmog", Description = "Minion;" }) and
        getObjectFromGUID(IDs.GothmogDice) ~= nil
    then
        DiceIndex = DiceIndex + 1
        getObjectFromGUID(IDs.GothmogDice).setPositionSmooth(Spots.ShadowDiceBox[DiceIndex], false, true)
    end

    coroutine.yield(0)
    --Shadow add the ruler dice if an Dark Chieftain Ruler is in play
    if getObjectFromGUID(IDs.ShadowRulerDice) ~= nil and InPlay({ Description = "DarkChieftain;" }) then
        DiceIndex = DiceIndex + 1
        getObjectFromGUID(IDs.ShadowRulerDice).setPositionSmooth(Spots.ShadowDiceBox[DiceIndex], false, true)
    end

    coroutine.yield(0)
    --FP gathers faction dice if a faction is any FP faction card is flipped over (active)
    if
        FactionActive({ Faction = "Spiders" }) or FactionActive({ Faction = "Corsairs" }) or
        FactionActive({ Faction = "Dunlendings" })
    then
        if getObjectFromGUID(IDs.ShadowFactionDice) ~= nil then
            DiceIndex = DiceIndex + 1
            getObjectFromGUID(IDs.ShadowFactionDice).setPositionSmooth(Spots.ShadowDiceBox[DiceIndex], false,
                true)
        else
            print(--[[ui:turn.missingShadowFaction]]"Uhoh! Can't find Shadow Faction Dice!")
        end
    end

    --always return 1 from a coroutine
    return 1
end

function RollActionDiceCoroutine()
    local IDs = Global.call("GetIDs")
    local FR = 180 --FPP Dice Y orientation.
    local SR = 0 --SP Dice Y orientation
    if CompactMode then
        FR = FR + 180
    end

    --roll, then organize all dice in the Diceboxes
    local ShadowRollAreaPosition = getObjectFromGUID(IDs.ShadowDiceBox).getPosition()
    local FreePeoplesRollAreaPosition = getObjectFromGUID(IDs.FreePeoplesDiceBox).getPosition()
    local RollAreaSize = { 10, 5, 13 }
    if CompactMode then
        ShadowRollAreaPosition = getObjectFromGUID(IDs.ShadowUsedDiceArea).getPosition()
        FreePeoplesRollAreaPosition = getObjectFromGUID(IDs.FreePeoplesUsedDiceArea).getPosition()
        RollAreaSize = { 9, 5, 9 }
    end

    --roll shadow action dice
    ShadowDicePool = {}
    for _, Obj in pairs(
        Physics.cast(
            {
                origin = ShadowRollAreaPosition,
                direction = { 0, 1, 0 },
                type = 3,
                size = RollAreaSize,
                orientation = { 0, 0, 0 },
                max_distance = 0,
                debug = false
            }
        )
    ) do
        if string.find(Obj.hit_object.getDescription(), "Dice;") ~= nil then
            table.insert(ShadowDicePool, Obj.hit_object.getGUID())
        end
    end

    --scan free peoples dice box for action dice
    FreePeoplesDicePool = {}
    for _, Obj in pairs(
        Physics.cast(
            {
                origin = FreePeoplesRollAreaPosition,
                direction = { 0, 1, 0 },
                type = 3,
                size = RollAreaSize,
                orientation = { 0, 0, 0 },
                max_distance = 0,
                debug = false
            }
        )
    ) do
        if string.find(Obj.hit_object.getDescription(), "Dice;") ~= nil then
            table.insert(FreePeoplesDicePool, Obj.hit_object.getGUID())
        end
    end

    --roll ShadowDice
    for I = 1, #ShadowDicePool do
        getObjectFromGUID(ShadowDicePool[I]).randomize()
        Wait.time(
            function ()
                getObjectFromGUID(ShadowDicePool[I]).randomize()
            end,
            0.5
        )
    end

    coroutine.yield(0)
    --roll FreePeoplesDice
    for I = 1, #FreePeoplesDicePool do
        getObjectFromGUID(FreePeoplesDicePool[I]).randomize()
        Wait.time(
            function ()
                getObjectFromGUID(FreePeoplesDicePool[I]).randomize()
            end,
            0.5
        )
    end

    --wait for all Dice to finish rolling
    local Done = true
    repeat
        coroutine.yield(0)
        Done = true --assume true until proven false.
        for I = 1, #ShadowDicePool do
            if not getObjectFromGUID(ShadowDicePool[I]).resting then
                Done = false
                break
            end
        end

        if Done then
            for I = 1, #FreePeoplesDicePool do
                if not getObjectFromGUID(FreePeoplesDicePool[I]).resting then
                    Done = false
                    break
                end
            end
        end
    until Done
    --update huntbox dice tables
    HuntBoxShadowDiceArray = {}
    HuntBoxFreePeoplesDiceArray = {}
    for _, Obj in pairs(
        Physics.cast(
            {
                origin = { -31.66, 1.02, -20.80 },
                direction = { 0, 1, 0 },
                type = 3,
                size = { 9, 1, 7 },
                orientation = { 0, 0, 0 },
                max_distance = 0,
                debug = false
            }
        )
    ) do
        if
            string.find(Obj.hit_object.getDescription(), "Dice;") ~= nil and
            string.find(Obj.hit_object.getDescription(), "Shadow;") ~= nil
        then
            table.insert(HuntBoxShadowDiceArray, Obj.hit_object.getGUID())
        end

        if
            string.find(Obj.hit_object.getDescription(), "Dice;") ~= nil and
            string.find(Obj.hit_object.getDescription(), "FreePeoples;") ~= nil
        then
            table.insert(HuntBoxFreePeoplesDiceArray, Obj.hit_object.getGUID())
        end
    end

    local ResultText = --[[ui:turn.shadowRoll]]"\nThe Shadow Rolled: "
    --organize shadow action dice
    for I = 1, #ShadowDicePool do
        getObjectFromGUID(ShadowDicePool[I]).setPosition(Spots.ShadowDiceBox[I])
        ResultText = ResultText .. " [" .. diceCaption(getObjectFromGUID(ShadowDicePool[I]).getRotationValue()) .. "]"
        --eye result?
        if string.find(getObjectFromGUID(ShadowDicePool[I]).getRotationValue(), "Eye") ~= nil then
            table.insert(HuntBoxShadowDiceArray, ShadowDicePool[I])
        end
    end

    printToAll(ResultText, { 1, 0.3, 0.3 })
    ResultText = --[[ui:turn.freeRoll]]"\nThe Free Peoples Rolled: "
    --organize FP action dice
    for I = 1, #FreePeoplesDicePool do
        ResultText = ResultText .. " [" .. diceCaption(getObjectFromGUID(FreePeoplesDicePool[I]).getRotationValue()) .. "]"
        --eye result?
        if string.find(getObjectFromGUID(FreePeoplesDicePool[I]).getRotationValue(), "Eye") ~= nil then
            table.insert(HuntBoxFreePeoplesDiceArray, FreePeoplesDicePool[I])
        end
    end

    printToAll(ResultText, { 0.3, 0.3, 1 })

    -- Keep all rolled Eyes visible until players resolve the LoME choice
    -- and the KoME discard. The Hunt pad reads the dice left in the zone.
    local function placeEyes(diceIds, positions)
        for index, id in ipairs(diceIds) do
            local die = getObjectFromGUID(id)
            die.setPositionSmooth(positions[index], false, true)
            -- SetDiceFace also matches the special "Eye + Remove" face.
            Global.call("SetDiceFace", { Dice = die, Value = "Eye" })
        end
    end

    placeEyes(HuntBoxShadowDiceArray, Spots.ShadowHuntBoxDice)
    placeEyes(HuntBoxFreePeoplesDiceArray, Spots.FreePeoplesHuntBoxDice)

    --line up action dice by type
    local SDI = 0 --shadow dice index
    local FPDI = 0 --FP dice index
    for DF = 1, 6 do
        --line up shadow action dice
        for I = 1, #ShadowDicePool do
            --ignore eyes and group by face
            if
                getObjectFromGUID(ShadowDicePool[I]).getValue() == DF and
                string.find(getObjectFromGUID(ShadowDicePool[I]).getRotationValue(), "Eye") == nil
            then
                SDI = SDI + 1
                if CompactMode then
                    getObjectFromGUID(ShadowDicePool[I]).setPosition(Spots.CompactShadowDiceLine[SDI])
                else
                    getObjectFromGUID(ShadowDicePool[I]).setPosition(Spots.ShadowDiceBox[SDI])
                end

                --align Y rotation (don't use set dice face funtion!)
                getObjectFromGUID(ShadowDicePool[I]).setRotationSmooth(
                    {
                        getObjectFromGUID(ShadowDicePool[I]).getRotation().x,
                        SR,
                        getObjectFromGUID(ShadowDicePool[I]).getRotation().z
                    },
                    false,
                    false
                )
            end
        end

        --organize FP action dice
        for I = 1, #FreePeoplesDicePool do
            --ignore eyes and group by face
            if
                getObjectFromGUID(FreePeoplesDicePool[I]).getValue() == DF and
                string.find(getObjectFromGUID(FreePeoplesDicePool[I]).getRotationValue(), "Eye") == nil
            then
                FPDI = FPDI + 1
                if CompactMode then
                    getObjectFromGUID(FreePeoplesDicePool[I]).setPosition(Spots.CompactFreePeoplesDiceLine[FPDI])
                else
                    getObjectFromGUID(FreePeoplesDicePool[I]).setPosition(Spots.FreePeoplesDiceBox[FPDI])
                end

                --align Y rotation (don't use set dice face funtion!)
                getObjectFromGUID(FreePeoplesDicePool[I]).setRotationSmooth(
                    {
                        getObjectFromGUID(FreePeoplesDicePool[I]).getRotation().x,
                        FR,
                        getObjectFromGUID(FreePeoplesDicePool[I]).getRotation().z
                    },
                    false,
                    false
                )
            end
        end
    end

    --update dice stats
    for I = 1, #FreePeoplesDicePool do
        Global.call(
            "UpdateDiceStats",
            {
                Result = getObjectFromGUID(FreePeoplesDicePool[I]).getRotationValue(),
                Type = "Action",
                Side = "FreePeoples"
            }
        )
    end

    for I = 1, #ShadowDicePool do
        Global.call(
            "UpdateDiceStats",
            { Result = getObjectFromGUID(ShadowDicePool[I]).getRotationValue(), Type = "Action", Side = "Shadow" }
        )
    end

    return 1
end

function AddFreePeopleDiceToHunt(diceObject)
    table.insert(HuntBoxFreePeoplesDiceArray, diceObject.getGUID())
end

-- Params: {ID="", Name="",Description=""}
function InPlay(Params)
    local ids = Global.call("GetIDs")
    if Params.ID == nil then
        Params.ID = ""
    end

    if Params.Description == nil then
        Params.Description = ""
    end

    for O, Obj in pairs(getAllObjects()) do
        --is object on the board?{37, 0.99, -25}{-37, 0.99, 25}
        if Obj.getPosition().z >= -25 and Obj.getPosition().z <= 25 then
            if Obj.getPosition().x >= -37 and Obj.getPosition().x <= 37 then
                if
                    (not Params.Role or characterRole(Obj, ids) == Params.Role or
                        (Params.Alternate and characterRole(Obj, ids) == Params.Alternate)) and
                    (Params.ID == "" or Obj.getGUID() == Params.ID) and
                    (Params.Description == "" or string.find(Obj.getDescription(), Params.Description) ~= nil)
                then
                    return true
                end
            end
        end
    end

    return false
end

-- Params: {Name=""}
function InFellowship(Params)
    local ids = Global.call("GetIDs")
    for _, Obj in pairs(
        Physics.cast(
            {
                origin = { 27.59, 0.86, 20.04 },
                direction = { 0, 1, 0 },
                type = 3,
                size = { 3, 2, 9.5 },
                orientation = { 0, 0, 0 },
                max_distance = 0,
                debug = false
            }
        )
    ) do
        if characterRole(Obj.hit_object, ids) == Params.Role then
            return true
        end
    end

    return false
end

-- returns table of fellowship names
function GetFellowshipCompanions()
    local CompanionList = {}
    for _, Obj in pairs(
        Physics.cast(
            {
                origin = { 27.6, 0.86, 20 },
                direction = { 0, 1, 0 },
                type = 3,
                size = { 3, 2, 9.5 },
                orientation = { 0, 0, 0 },
                max_distance = 0,
                debug = false
            }
        )
    ) do
        if Obj.hit_object.type == "Figurine" and string.find(Obj.hit_object.getDescription(), "Character;") ~= nil then
            table.insert(CompanionList, Obj.hit_object.getName())
        end
    end

    return CompanionList
end

-- Params: Faction=""  ex: DeadMen, Ents, Eagles, Spiders, Dunlendings, Corsairs
function FactionActive(Params)
    local IDs = Global.call("GetIDs")

    --make sure WoME expansion is in play
    if not WarriorsOfMiddleEarth then
        return false
    end

    --make sure faction card exists
    if getObjectFromGUID(IDs.WoME[Params.Faction .. "FactionCard"]) == nil then
        return false
    end

    --make sure faction card is flipped over
    if
        getObjectFromGUID(IDs.WoME[Params.Faction .. "FactionCard"]).getRotation().z >= 90 and
        getObjectFromGUID(IDs.WoME[Params.Faction .. "FactionCard"]).getRotation().z <= 270
    then
        return true
    else
        return false
    end
end

-- Params: id="", position={x,y,z}, name="", description=""
function CheckDeck(Params)
    -- If the deck no longer exists, try to re-detect it at the specified position and return it's ID (or null if none found)
    if getObjectFromGUID(Params.id) ~= nil then
        return Params.id
    else
        if Params.position ~= nil then
            for _, Obj in pairs(
                Physics.cast(
                    {
                        origin = Params.position,
                        direction = { 0, 1, 0 },
                        type = 2,
                        size = { 1, 1, 1 },
                        orientation = { 0, 0, 0 },
                        max_distance = 0,
                        debug = false
                    }
                )
            ) do
                if Obj.hit_object.tag == "Deck" then
                    if Params.name ~= nil then
                        Obj.hit_object.setName(Params.name)
                    end

                    if Params.description ~= nil then
                        Obj.hit_object.setDescription(Params.description)
                    end

                    return Obj.hit_object.getGUID()
                end
            end
        end
    end

    return ""
end

local drawCaptions = {
    ["Character Event"] = {
        --[[ui:turn.characterOne]]"Character Event card",
        --[[ui:turn.characterFew]]"Character Event cards",
        --[[ui:turn.characterMany]]"Character Event cards"
    },
    ["Strategy Event"] = {
        --[[ui:turn.strategyOne]]"Strategy Event card",
        --[[ui:turn.strategyFew]]"Strategy Event cards",
        --[[ui:turn.strategyMany]]"Strategy Event cards"
    },
    ["Faction"] = {
        --[[ui:turn.factionOne]]"Faction card",
        --[[ui:turn.factionFew]]"Faction cards",
        --[[ui:turn.factionMany]]"Faction cards"
    },
}

-- Params: deckid="", count=1, player="", deckname="", deckspot={x,y,z}
function DrawFromDeck(Params)
    if Params.deckname == nil then
        Params.deckname = ""
    end

    local DrawCount = 0
    for C = 1, Params.count do
        if getObjectFromGUID(Params.deckid) ~= nil then --try by guid
            getObjectFromGUID(Params.deckid).deal(1, Params.player)
            DrawCount = DrawCount + 1
        elseif Params.deckspot ~= nil then
            --try to draw from a deck at that spot
            local Success = false
            for _, Obj in pairs(
                Physics.cast(
                    {
                        origin = Params.deckspot,
                        direction = { 0, 1, 0 },
                        type = 2,
                        size = { 1, 1, 1 },
                        orientation = { 0, 0, 0 },
                        max_distance = 0,
                        debug = true
                    }
                )
            ) do
                if Obj.hit_object.tag == "Deck" then
                    Obj.hit_object.deal(1, Params.player)
                    DrawCount = DrawCount + 1
                    Success = true
                    break
                end
            end

            --look for 1 last card in the spot
            if not Success then
                for _, Obj in pairs(
                    Physics.cast(
                        {
                            origin = Params.deckspot,
                            direction = { 0, 1, 0 },
                            type = 2,
                            size = { 1, 1, 1 },
                            orientation = { 0, 0, 0 },
                            max_distance = 0,
                            debug = true
                        }
                    )
                ) do
                    if Obj.hit_object.tag == "Card" then
                        Obj.hit_object.deal(1, Params.player)
                        DrawCount = DrawCount + 1
                        break
                    end
                end
            end
        end
    end

    if Params.deckname == nil then
        Params.deckname = ""
    end

    local forms = drawCaptions[Params.deckname]
    if DrawCount == 1 then
        Params.deckname = Params.deckname .. " card"
    else
        Params.deckname = Params.deckname .. " cards"
    end

    local cards = forms and countedText(DrawCount, forms[1], forms[2], forms[3]) or Params.deckname
    printToAll(
        --[[text:turn.draw]]seatCaption(Params.player) .. " player draws " .. DrawCount .. " " .. cards .. "."--[[/text]],
        Player[Params.player].color
    )
end

function MoveGamePanel(SpotName)
    self.setPositionSmooth(Spots.GamePanel[SpotName].Position, false, false)
    self.setRotationSmooth(Spots.GamePanel[SpotName].Rotation, false, false)
    self.setScale(Spots.GamePanel[SpotName].Scale)
end

-- Params: {Text="", Var="", Default=""}
function ReadTag(Params)
    -- returns a value read from a line of text:  ex: System:ABCDE; will return ABCDE,or the default value if not found
    if Params.Default == nil then
        Params.Default = ""
    end

    local VarValue = string.match(Params.Text, Params.Var .. ":.-;")
    if VarValue == nil then
        return Params.Default
    else
        VarValue = string.sub(VarValue, string.len(Params.Var) + 2, -2)
        return VarValue
    end
end

function IsTeamPlayer(params)
    return VersusMode == VersusType.TwoVersusTwo
        or (VersusMode == VersusType.OneVersusTwo and (params.color == "Red" or params.color == "Yellow"))
end
