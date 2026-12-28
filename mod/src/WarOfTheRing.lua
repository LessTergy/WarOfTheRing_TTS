require('!/DiceRole')
-- luacheck: read globals diceRole diceCaption
require('!/MapController')
require('!/IdController')
-- luacheck: globals Regions
-- luacheck: read globals GetIDs IDsBase isRingFigure figureRole
require('!/BreakingOfTheFellowshipController')
require('!/FateOfEreborExpansionController')
require('!/KingsExpansionController')
require('!/UnitRole')
-- luacheck: read globals unitRole
local captions = {
    ["Elf Elite"] = --[[ui:misc.captionElfElite]]"Elf Elite",
    ["Gandalf the White: Emissary from the West"] = --[[ui:misc.captionGandalftheWhiteEmissaryfromtheWest]]"Gandalf the White: Emissary from the West",
    ["Gimli"] = --[[ui:misc.captionGimli]]"Gimli",
    ["Gollum"] = --[[ui:misc.captionGollum]]"Gollum",
    ["Isengard Regular"] = --[[ui:misc.captionIsengardRegular]]"Isengard Regular",
    ["Legolas"] = --[[ui:misc.captionLegolas]]"Legolas",
    ["Meriadoc"] = --[[ui:misc.captionMeriadoc]]"Meriadoc",
    ["Nazgûl"] = --[[ui:misc.captionNazgl]]"Nazgûl",
    ["Peregrin"] = --[[ui:misc.captionPeregrin]]"Peregrin",
    ["Rohan Elite"] = --[[ui:misc.captionRohanElite]]"Rohan Elite",
    ["Rohan Leader"] = --[[ui:misc.captionRohanLeader]]"Rohan Leader",
    ["Saruman: Corrupted Wizard"] = --[[ui:misc.captionSarumanCorruptedWizard]]"Saruman: Corrupted Wizard",
    ["Sauron Elite"] = --[[ui:misc.captionSauronElite]]"Sauron Elite",
    ["Sauron Regular"] = --[[ui:misc.captionSauronRegular]]"Sauron Regular",
    ["Southron/Easterling Elite"] = --[[ui:misc.captionSouthronEasterlingElite]]"Southron/Easterling Elite",
    ["Southron/Easterling Regular"] = --[[ui:misc.captionSouthronEasterlingRegular]]"Southron/Easterling Regular",
    ["Strider"] = --[[ui:misc.captionStrider]]"Strider",
    ["The Ring-bearers"] = --[[ui:misc.captionTheRingbearers]]"The Ring-bearers",
    ["out of play"] = --[[ui:misc.captionoutofplay]]"out of play",
    ["Free Peoples"] = --[[ui:misc.captionFreePeoples]]"Free Peoples",
    ["Blue"] = --[[ui:misc.captionBlue]]"Blue",
    ["Red"] = --[[ui:misc.captionRed]]"Red",
    ["Yellow"] = --[[ui:misc.captionYellow]]"Yellow",
    ["Green"] = --[[ui:misc.captionGreen]]"Green",
    ["Black"] = --[[ui:misc.captionBlack]]"Black",
    ["Grey"] = --[[ui:misc.captionGrey]]"Grey",
    ["Andrast"] = --[[ui:regions.Andrast]]"Andrast",
    ["Anfalas"] = --[[ui:regions.Anfalas]]"Anfalas",
    ["Angmar"] = --[[ui:regions.Angmar]]"Angmar",
    ["Arnor"] = --[[ui:regions.Arnor]]"Arnor",
    ["Ash Mountains"] = --[[ui:regions.AshMountains]]"Ash Mountains",
    ["Barad~Dur"] = --[[ui:regions.BaradDur]]"Barad~Dur",
    ["Bree"] = --[[ui:regions.Bree]]"Bree",
    ["Buchland"] = --[[ui:regions.Buchland]]"Buchland",
    ["Cardolan"] = --[[ui:regions.Cardolan]]"Cardolan",
    ["Carrock"] = --[[ui:regions.Carrock]]"Carrock",
    ["Crack of Doom"] = --[[ui:regions.CrackofDoom]]"Crack of Doom",
    ["Dagorlad"] = --[[ui:regions.Dagorlad]]"Dagorlad",
    ["Dale"] = --[[ui:regions.Dale]]"Dale",
    ["Dead Marshes"] = --[[ui:regions.DeadMarshes]]"Dead Marshes",
    ["Dimrill Dale"] = --[[ui:regions.DimrillDale]]"Dimrill Dale",
    ["Dol Amroth"] = --[[ui:regions.DolAmroth]]"Dol Amroth",
    ["Dol Guldur"] = --[[ui:regions.DolGuldur]]"Dol Guldur",
    ["Druadan Forest"] = --[[ui:regions.DruadanForest]]"Druadan Forest",
    ["Druwaith Iaur"] = --[[ui:regions.DruwaithIaur]]"Druwaith Iaur",
    ["Eagles' Eyrie"] = --[[ui:regions.EaglesEyrie]]"Eagles' Eyrie",
    ["East Harondor"] = --[[ui:regions.EastHarondor]]"East Harondor",
    ["East Rhun"] = --[[ui:regions.EastRhun]]"East Rhun",
    ["Eastemnet"] = --[[ui:regions.Eastemnet]]"Eastemnet",
    ["Eastern Brown Lands"] = --[[ui:regions.EasternBrownLands]]"Eastern Brown Lands",
    ["Eastern Emyn Muil"] = --[[ui:regions.EasternEmynMuil]]"Eastern Emyn Muil",
    ["Eastern Mirkwood"] = --[[ui:regions.EasternMirkwood]]"Eastern Mirkwood",
    ["Edoras"] = --[[ui:regions.Edoras]]"Edoras",
    ["Enedwaith"] = --[[ui:regions.Enedwaith]]"Enedwaith",
    ["Erebor"] = --[[ui:regions.Erebor]]"Erebor",
    ["Erech"] = --[[ui:regions.Erech]]"Erech",
    ["Ered Luin"] = --[[ui:regions.EredLuin]]"Ered Luin",
    ["Ettenmoors"] = --[[ui:regions.Ettenmoors]]"Ettenmoors",
    ["Evendim"] = --[[ui:regions.Evendim]]"Evendim",
    ["Fangorn"] = --[[ui:regions.Fangorn]]"Fangorn",
    ["Far Harad"] = --[[ui:regions.FarHarad]]"Far Harad",
    ["Folde"] = --[[ui:regions.Folde]]"Folde",
    ["Fords of Bruinen"] = --[[ui:regions.FordsofBruinen]]"Fords of Bruinen",
    ["Fords of Isen"] = --[[ui:regions.FordsofIsen]]"Fords of Isen",
    ["Forlindon"] = --[[ui:regions.Forlindon]]"Forlindon",
    ["Gap of Rohan"] = --[[ui:regions.GapofRohan]]"Gap of Rohan",
    ["Gladden Fields"] = --[[ui:regions.GladdenFields]]"Gladden Fields",
    ["Goblin's Gate"] = --[[ui:regions.GoblinsGate]]"Goblin's Gate",
    ["Gorgoroth"] = --[[ui:regions.Gorgoroth]]"Gorgoroth",
    ["Grey Havens"] = --[[ui:regions.GreyHavens]]"Grey Havens",
    ["Harlindon"] = --[[ui:regions.Harlindon]]"Harlindon",
    ["Helm's Deep"] = --[[ui:regions.HelmsDeep]]"Helm's Deep",
    ["High Pass"] = --[[ui:regions.HighPass]]"High Pass",
    ["Hollin"] = --[[ui:regions.Hollin]]"Hollin",
    ["Iron Hills"] = --[[ui:regions.IronHills]]"Iron Hills",
    ["Khand"] = --[[ui:regions.Khand]]"Khand",
    ["Lamedon"] = --[[ui:regions.Lamedon]]"Lamedon",
    ["Lorien"] = --[[ui:regions.Lorien]]"Lorien",
    ["Lossarnach"] = --[[ui:regions.Lossarnach]]"Lossarnach",
    ["Minas Morgul"] = --[[ui:regions.MinasMorgul]]"Minas Morgul",
    ["Minas Tirith"] = --[[ui:regions.MinasTirith]]"Minas Tirith",
    ["Minbiriath"] = --[[ui:regions.Minbiriath]]"Minbiriath",
    ["Morannon"] = --[[ui:regions.Morannon]]"Morannon",
    ["Moria"] = --[[ui:regions.Moria]]"Moria",
    ["Mount Doom 1"] = --[[ui:regions.MountDoom1]]"Mount Doom 1",
    ["Mount Doom 2"] = --[[ui:regions.MountDoom2]]"Mount Doom 2",
    ["Mount Doom 3"] = --[[ui:regions.MountDoom3]]"Mount Doom 3",
    ["Mount Doom 4"] = --[[ui:regions.MountDoom4]]"Mount Doom 4",
    ["Mount Doom 5"] = --[[ui:regions.MountDoom5]]"Mount Doom 5",
    ["Mount Gram"] = --[[ui:regions.MountGram]]"Mount Gram",
    ["Mount Gundabad"] = --[[ui:regions.MountGundabad]]"Mount Gundabad",
    ["Narrows of the Forest"] = --[[ui:regions.NarrowsoftheForest]]"Narrows of the Forest",
    ["Near Harad"] = --[[ui:regions.NearHarad]]"Near Harad",
    ["Noman-Lands"] = --[[ui:regions.NomanLands]]"Noman-Lands",
    ["North Anduin Vale"] = --[[ui:regions.NorthAnduinVale]]"North Anduin Vale",
    ["North Downs"] = --[[ui:regions.NorthDowns]]"North Downs",
    ["North Dunland"] = --[[ui:regions.NorthDunland]]"North Dunland",
    ["North Ered Luin"] = --[[ui:regions.NorthEredLuin]]"North Ered Luin",
    ["North Ithilien"] = --[[ui:regions.NorthIthilien]]"North Ithilien",
    ["North Rhun"] = --[[ui:regions.NorthRhun]]"North Rhun",
    ["Northern Dorwinion"] = --[[ui:regions.NorthernDorwinion]]"Northern Dorwinion",
    ["Northern Mirkwood"] = --[[ui:regions.NorthernMirkwood]]"Northern Mirkwood",
    ["Northern Rhovanion"] = --[[ui:regions.NorthernRhovanion]]"Northern Rhovanion",
    ["Nurn"] = --[[ui:regions.Nurn]]"Nurn",
    ["Old Ford"] = --[[ui:regions.OldFord]]"Old Ford",
    ["Old Forest"] = --[[ui:regions.OldForest]]"Old Forest",
    ["Old Forest Road"] = --[[ui:regions.OldForestRoad]]"Old Forest Road",
    ["Orthanc"] = --[[ui:regions.Orthanc]]"Orthanc",
    ["Osgiliath"] = --[[ui:regions.Osgiliath]]"Osgiliath",
    ["Parth Celebrant"] = --[[ui:regions.ParthCelebrant]]"Parth Celebrant",
    ["Pelargir"] = --[[ui:regions.Pelargir]]"Pelargir",
    ["Rhosgobel"] = --[[ui:regions.Rhosgobel]]"Rhosgobel",
    ["Rivendell"] = --[[ui:regions.Rivendell]]"Rivendell",
    ["South Andium Vale"] = --[[ui:regions.SouthAndiumVale]]"South Andium Vale",
    ["South Downs"] = --[[ui:regions.SouthDowns]]"South Downs",
    ["South Dunland"] = --[[ui:regions.SouthDunland]]"South Dunland",
    ["South Ered Luin"] = --[[ui:regions.SouthEredLuin]]"South Ered Luin",
    ["South Ithilien"] = --[[ui:regions.SouthIthilien]]"South Ithilien",
    ["South Rhun"] = --[[ui:regions.SouthRhun]]"South Rhun",
    ["Southern Dorwinion"] = --[[ui:regions.SouthernDorwinion]]"Southern Dorwinion",
    ["Southern Murkwood"] = --[[ui:regions.SouthernMurkwood]]"Southern Murkwood",
    ["Southern Rhovanion"] = --[[ui:regions.SouthernRhovanion]]"Southern Rhovanion",
    ["Tharbad"] = --[[ui:regions.Tharbad]]"Tharbad",
    ["The Shire"] = --[[ui:regions.TheShire]]"The Shire",
    ["Tower Hills"] = --[[ui:regions.TowerHills]]"Tower Hills",
    ["Trollshaws"] = --[[ui:regions.Trollshaws]]"Trollshaws",
    ["Umbar"] = --[[ui:regions.Umbar]]"Umbar",
    ["Vale of the Carnen"] = --[[ui:regions.ValeoftheCarnen]]"Vale of the Carnen",
    ["Vale of the Celduin"] = --[[ui:regions.ValeoftheCelduin]]"Vale of the Celduin",
    ["Weather Hills"] = --[[ui:regions.WeatherHills]]"Weather Hills",
    ["West Harondor"] = --[[ui:regions.WestHarondor]]"West Harondor",
    ["Westemnet"] = --[[ui:regions.Westemnet]]"Westemnet",
    ["Western Brown Lands"] = --[[ui:regions.WesternBrownLands]]"Western Brown Lands",
    ["Western Emyn Muil"] = --[[ui:regions.WesternEmynMuil]]"Western Emyn Muil",
    ["Western Mirkwood"] = --[[ui:regions.WesternMirkwood]]"Western Mirkwood",
    ["Withered Heath"] = --[[ui:regions.WitheredHeath]]"Withered Heath",
    ["Woodland Realm"] = --[[ui:regions.WoodlandRealm]]"Woodland Realm",
    ["Army 1 Free Peoples"] = --[[ui:regions.Army1FreePeoples]]"Army 1 Free Peoples",
    ["Army 1 Shadow"] = --[[ui:regions.Army1Shadow]]"Army 1 Shadow",
    ["Army 2 Free Peoples"] = --[[ui:regions.Army2FreePeoples]]"Army 2 Free Peoples",
    ["Army 2 Shadow"] = --[[ui:regions.Army2Shadow]]"Army 2 Shadow",
    ["Army 3 Free Peoples"] = --[[ui:regions.Army3FreePeoples]]"Army 3 Free Peoples",
    ["Army 3 Shadow"] = --[[ui:regions.Army3Shadow]]"Army 3 Shadow",
    ["Dol Amroth Stronghold"] = --[[ui:regions.DolAmrothStronghold]]"Dol Amroth Stronghold",
    ["Erebor Stronghold"] = --[[ui:regions.EreborStronghold]]"Erebor Stronghold",
    ["Grey Havens Stronghold"] = --[[ui:regions.GreyHavensStronghold]]"Grey Havens Stronghold",
    ["Helm's Deep Stronghold"] = --[[ui:regions.HelmsDeepStronghold]]"Helm's Deep Stronghold",
    ["Lorien Stronghold"] = --[[ui:regions.LorienStronghold]]"Lorien Stronghold",
    ["Minas Tirith Stronghold"] = --[[ui:regions.MinasTirithStronghold]]"Minas Tirith Stronghold",
    ["Rivendell Stronghold"] = --[[ui:regions.RivendellStronghold]]"Rivendell Stronghold",
    ["Woodland Realm Stronghold"] = --[[ui:regions.WoodlandRealmStronghold]]"Woodland Realm Stronghold",
    ["Shadow Stronghold 1"] = --[[ui:regions.ShadowStronghold1]]"Shadow Stronghold 1",
    ["Shadow Stronghold 2"] = --[[ui:regions.ShadowStronghold2]]"Shadow Stronghold 2",
    ["Dwarven Reinforcements"] = --[[ui:regions.DwarvenReinforcements]]"Dwarven Reinforcements",
    ["Elven Reinforcements"] = --[[ui:regions.ElvenReinforcements]]"Elven Reinforcements",
    ["Gondor Reinforcements"] = --[[ui:regions.GondorReinforcements]]"Gondor Reinforcements",
    ["North Reinforcements"] = --[[ui:regions.NorthReinforcements]]"North Reinforcements",
    ["Rohan Reinforcements"] = --[[ui:regions.RohanReinforcements]]"Rohan Reinforcements",
    ["Haradrim Reinforcements"] = --[[ui:regions.HaradrimReinforcements]]"Haradrim Reinforcements",
    ["Isengard Reinforcements"] = --[[ui:regions.IsengardReinforcements]]"Isengard Reinforcements",
    ["Nazgul Reinforcements"] = --[[ui:regions.NazgulReinforcements]]"Nazgul Reinforcements",
    ["Sauron Reinforcements"] = --[[ui:regions.SauronReinforcements]]"Sauron Reinforcements",
    ["Fellowship Box"] = --[[ui:regions.FellowshipBox]]"Fellowship Box",
    ["(Unknown Region)"] = --[[ui:regions.UnknownRegion]]"(Unknown Region)",
    ["Dwarves"] = --[[ui:regions.Dwarves]]"Dwarves",
    ["Elves"] = --[[ui:regions.Elves]]"Elves",
    ["Gondor"] = --[[ui:regions.Gondor]]"Gondor",
    ["Haradrim"] = --[[ui:regions.Haradrim]]"Haradrim",
    ["Isengard"] = --[[ui:regions.Isengard]]"Isengard",
    ["North"] = --[[ui:regions.North]]"North",
    ["Rohan"] = --[[ui:regions.Rohan]]"Rohan",
    ["Sauron"] = --[[ui:regions.Sauron]]"Sauron",
    ["Shadow"] = --[[ui:regions.Shadow]]"Shadow",
    ["FreePeoples"] = --[[ui:regions.FreePeoples]]"FreePeoples",
}

local function mapCaption(key)
    return captions[key] or key
end

-- A control marker can move. Its current region takes precedence over its starting location.
local startingRegions = {
    ["7d50c0"] = "Erebor Stronghold",
    ["c9bcd7"] = "Helm's Deep Stronghold",
    ["e9e0b5"] = "Angmar",
    ["6289d0"] = "Barad~Dur",
    ["8f175c"] = "Dale",
    ["701895"] = "Dol Amroth",
    ["0d58c8"] = "Dol Guldur",
    ["4eba26"] = "Edoras",
    ["db77a1"] = "Erebor",
    ["aba559"] = "Far Harad",
    ["655fed"] = "Grey Havens",
    ["ef398b"] = "Helm's Deep",
    ["0da6ee"] = "Lorien",
    ["a619a1"] = "Minas Morgul",
    ["3c44c9"] = "Minas Tirith",
    ["48da62"] = "Morannon",
    ["7dd40b"] = "Moria",
    ["8f9669"] = "Mount Gundabad",
    ["b3b00f"] = "Orthanc",
    ["47fb19"] = "Pelargir",
    ["375b9f"] = "Rivendell",
    ["9dac33"] = "The Shire",
    ["598848"] = "Umbar",
    ["8083d7"] = "Woodland Realm",
    ["4a4ad0"] = "Angmar",
    ["4b6325"] = "Barad~Dur",
    ["8387e2"] = "Bree",
    ["bd93a8"] = "Carrock",
    ["189a1d"] = "Dale",
    ["1533a6"] = "Dol Amroth",
    ["0dc5a3"] = "Dol Guldur",
    ["f8deb4"] = "Edoras",
    ["d39196"] = "Erebor",
    ["29981e"] = "Ered Luin",
    ["491fee"] = "Far Harad",
    ["3d8fc0"] = "Folde",
    ["82c274"] = "Grey Havens",
    ["04cc5c"] = "Helm's Deep",
    ["492ce6"] = "Iron Hills",
    ["493e63"] = "Lamedon",
    ["e6a2e7"] = "Lorien",
    ["2b8659"] = "Lossarnach",
    ["d223d7"] = "Minas Morgul",
    ["0b11f6"] = "Minas Tirith",
    ["6c8b46"] = "Morannon",
    ["7f4611"] = "Moria",
    ["0826a6"] = "Mount Gundabad",
    ["6b6283"] = "Near Harad",
    ["df288e"] = "North Dunland",
    ["00bec1"] = "North Rhun",
    ["6823dc"] = "Nurn",
    ["b236a8"] = "Orthanc",
    ["e51a43"] = "Pelargir",
    ["cd5313"] = "Rivendell",
    ["f57210"] = "South Dunland",
    ["1d784f"] = "South Rhun",
    ["826de5"] = "The Shire",
    ["0171e3"] = "Umbar",
    ["5dc562"] = "Westemnet",
    ["e0771f"] = "Woodland Realm",
    ["55e47b"] = "Erebor",
    ["011a2a"] = "Helm's Deep",
    ["c537fa"] = "Ered Luin",
    ["7318b5"] = "Iron Hills",
    ["2df5ce"] = "South Rhun",
}

local function settlementRegion(obj)
    return ReadTag({ Text = obj.getGMNotes(), Var = "Region", Default = startingRegions[obj.getGUID()] or "" })
end

HuntBoxZoneID = "b06145"

GamePanelID = "6158a0"
SoundCubeID = "74cc15"
FellowshipRedZoneID = "458285"
FellowshipYellowZoneID = "652513"

-- Turn info
Round = 0
Turn = 0 -- count of turns
Phase = 0 -- tracks phase of the turn (1-6)
Mute = false -- mute sound?
Guide = ""
GuideLevel = 0
SearchingFellowship = false
CompactMode = false

-- expansions
LordsOfMiddleEarth = false
WarriorsOfMiddleEarth = false
KingsOfMiddleEarth = false
TheBreakingOfTheFellowship = false
TheFateOfErebor = false

-- settings
Scripting = true
RulesWarnings = true

-- boardsize
local BoardX = 36.5
local BoardZ = 25.0

-- victory points
VictoryPoints = { Shadow = 0, FreePeoples = 0 }

-- dice table
Dice = {
    Action = {
        -- Type
        Shadow = {
            -- Side
            Rolling = false,
            RollingTable = {}, -- list of combat dice actively rolling.
            RolledTable = {}, -- list of combat dice finished rolling.
            ResultTable = {}, -- table of roll results.
            ResultText = ""
        },
        -- Shadow
        FreePeoples = {
            -- Player
            Rolling = false,
            RollingTable = {}, -- list of combat dice actively rolling.
            RolledTable = {}, -- list of combat dice finished rolling.
            ResultTable = {}, -- table of roll results.
            ResultText = ""
        }
        -- FreePeoples
    },
    Stats = {
        Combat = {
            FreePeoples = { RollCount = 0, Results = { 0, 0, 0, 0, 0, 0 } },
            Shadow = { RollCount = 0, Results = { 0, 0, 0, 0, 0, 0 } }
        },
        -- Combat
        Action = {
            Shadow = { RollCount = 0, Results = {} },
            -- {Face="",Count=0}
            FreePeoples = { RollCount = 0, Results = {} }
            -- {Face="",Count=0}
        }
        -- Action
    }
    -- Stats
}

Nations = { "Dwarves", "Elves", "Gondor", "North", "Rohan", "Haradrim", "Isengard", "Sauron" }

PoliticalTrack = {
    -- Political Track Levels: 0=AtWar,1-3=AtPeace (1=closest to war)
    Gondor = { ID = "8ab5c1", Active = false, Level = 2, AtWar = false },
    Rohan = { ID = "f5ca1b", Active = false, Level = 3, AtWar = false },
    North = { ID = "07e059", Active = false, Level = 3, AtWar = false },
    Dwarves = { ID = "a55f2c", Active = false, Level = 3, AtWar = false },
    Elves = { ID = "fc2440", Active = true, Level = 3, AtWar = false },
    Sauron = { ID = "75a065", Active = true, Level = 1, AtWar = false },
    Isengard = { ID = "7f39c1", Active = true, Level = 1, AtWar = false },
    Haradrim = { ID = "52aff9", Active = true, Level = 2, AtWar = false }
}

Spots = {
    Compact = {
        CompanionCards = {
            Separated = {
                { -51.5, 0.98, -33 },
                { -56.5, 0.98, -33 },
                { -61.5, 0.98, -33 },
                { -46.5, 0.98, -45 },
                { -51.5, 0.98, -45 },
                { -56.5, 0.98, -45 },
                { -61.5, 0.98, -45 },
                { -66.5, 0.98, -45 },
                { -71.5, 0.98, -45 }
            },
            Searched = {
                { -52, 6, -25 },
                { -47, 6, -25 },
                { -42, 6, -25 },
                { -37, 6, -25 },
                { -32, 6, -25 },
                { -27, 6, -25 },
                { -22, 6, -25 },
                { -57, 6, -25 },
                { -62, 6, -25 }
            }
        }
    },
    CompanionCards = {
        Separated = {
            { 21.5, 0.97, 33 },
            { 26.5, 0.97, 33 },
            { 31.5, 0.97, 33 },
            { 36.5, 0.97, 33 },
            { 41.5, 0.97, 33 },
            { 46.5, 0.97, 33 },
            { 51.5, 0.97, 33 },
            { 16.5, 0.97, 33 },
            { 11.5, 0.97, 33 }
        },
        Searched = {
            { 21.5, 6, 26 },
            { 26.5, 6, 26 },
            { 31.5, 6, 26 },
            { 36.5, 6, 26 },
            { 41.5, 6, 26 },
            { 46.5, 6, 26 },
            { 51.5, 6, 26 },
            { 16.5, 6, 26 },
            { 11.5, 6, 26 }
        }
    }
}

function onLoad()
    if getObjectFromGUID(GamePanelID) == nil then
        Scripting = false
    end
    RestoreMute()
    InitRegions()
    InitGrid()

    getObjectFromGUID(FellowshipRedZoneID).setPosition({ 36.5, -2, 26.5 })
    getObjectFromGUID(FellowshipRedZoneID).setScale({ 35, 1, 1 })
    getObjectFromGUID(FellowshipYellowZoneID).setPosition({ 36.35, -2, 26.5 })
    getObjectFromGUID(FellowshipYellowZoneID).setScale({ 35, 1, 1 })
end

function GetNationFromText(Text)
    for F = 1, #Nations do
        if string.find(Text, Nations[F]) ~= nil then
            return Nations[F]
        end
    end

    if string.find(Text, "Elf;") ~= nil then
        return "Elves"
    end

    if string.find(Text, "Dwarf;") ~= nil then
        return "Dwarves"
    end

    if string.find(Text, "North;") ~= nil then
        return "North"
    end

    if string.find(Text, "Northmen;") ~= nil then
        return "North"
    end

    return ""
end

function GetSideFromText(Text)
    if string.find(Text, "Shadow") ~= nil then
        return "Shadow"
    elseif string.find(Text, "FreePeople") ~= nil then
        return "FreePeoples"
    end

    for F = 1, #Nations do
        if string.find(Text, Nations[F]) ~= nil then
            if F > 5 then
                return "Shadow"
            else
                return "FreePeoples"
            end
        end
    end

    return ""
end

local handColors = { ["822861"] = "Red", ["63b83a"] = "Blue", ["71d77a"] = "Yellow", ["588435"] = "Green" }

function onObjectEnterZone(zone, enter_object)
    if Scripting then
        if zone.getGUID() == HuntBoxZoneID then
            local die = diceRole(enter_object)
            if die == "ShadowAction" then
                printToAll(--[[ui:hunt.addedShadowActionDice]]"Shadow Action Dice added to the Hunt Box.", { 1, 0.4, 0.4 })
                enter_object.setGMNotes("HuntBox;")
            elseif die == "ShadowFaction" then
                printToAll(--[[ui:hunt.addedShadowFactionDie]]"Shadow Faction Die added to the Hunt Box.", { 1, 0.4, 0.4 })
                enter_object.setGMNotes("HuntBox;")
            elseif die == "Balrog" then
                printToAll(--[[ui:hunt.addedBalrogDie]]"Balrog Die added to the Hunt Box.", { 1, 0.4, 0.4 })
                enter_object.setGMNotes("HuntBox;")
            elseif die == "Gothmog" then
                printToAll(--[[ui:hunt.addedGothmogDie]]"Gothmog Die added to the Hunt Box.", { 1, 0.4, 0.4 })
                enter_object.setGMNotes("HuntBox;")
            elseif die == "FreePeoplesAction" then
                printToAll(--[[ui:hunt.addedFreePeoplesActionDie]]"Free Peoples Action Die added to the Hunt Box.", { 0.4, 0.4, 1 })
                enter_object.setGMNotes("HuntBox;")
            elseif die == "Vilya" then
                printToAll(--[[ui:hunt.addedVilyaActionDie]]"Vilya Action Die added to the Hunt Box.", { 0.4, 0.4, 1 })
                enter_object.setGMNotes("HuntBox;")
            elseif die == "Nenya" then
                printToAll(--[[ui:hunt.addedNenyaActionDie]]"Nenya Action Die added to the Hunt Box.", { 0.4, 0.4, 1 })
                enter_object.setGMNotes("HuntBox;")
            elseif die == "Narya" then
                printToAll(--[[ui:hunt.addedNaryaActionDie]]"Narya Action Die added to the Hunt Box.", { 0.4, 0.4, 1 })
                enter_object.setGMNotes("HuntBox;")
            end
        elseif zone.getGUID() == "ba2c6e" then -- Shadow side of huntbox
            SetDiceFace({ Dice = enter_object, Value = "Eye" })
        elseif zone.getGUID() == "9aab75" then -- FP side of huntbox
            -- DO NOTHING:SetDiceFace({Dice=enter_object,Value="Character"})
        elseif handColors[zone.getGUID()] then
            CheckHandLimit({ HandID = zone.getGUID(), HandColor = handColors[zone.getGUID()] })
        elseif zone.getGUID() == "128335" then -- fellowship card zone
            -- card and companion tag, but not already tagged as fellowship?
            if
                enter_object.type == "Card" and enter_object.getGUID() ~= IDsBase.Cards.RingBearers and
                string.find(enter_object.getDescription(), "Companion;") ~= nil and
                string.find(enter_object.getDescription(), "Fellowship;") == nil
            then
                enter_object.setDescription(enter_object.getDescription() .. "Fellowship;")
                FellowshipMenu()
            end
        end
    end
end

function onObjectLeaveZone(zone, leave_object)
    if Scripting then
        if zone.getGUID() == HuntBoxZoneID then
            local die = diceRole(leave_object)
            if die == "ShadowAction" then
                printToAll(--[[ui:hunt.removedShadowActionDice]]"Shadow Action Dice removed from the Hunt Box.", { 1, 0.4, 0.4 })
                leave_object.setGMNotes("")
            elseif die == "ShadowFaction" then
                printToAll(--[[ui:hunt.removedShadowFactionDie]]"Shadow Faction Die removed from the Hunt Box.", { 1, 0.4, 0.4 })
                leave_object.setGMNotes("")
            elseif die == "Balrog" then
                printToAll(--[[ui:hunt.removedBalrogDie]]"Balrog Die removed from the Hunt Box.", { 1, 0.4, 0.4 })
                leave_object.setGMNotes("")
            elseif die == "Gothmog" then
                printToAll(--[[ui:hunt.removedGothmogDie]]"Gothmog Die removed from the Hunt Box.", { 1, 0.4, 0.4 })
                leave_object.setGMNotes("")
            elseif die == "FreePeoplesAction" then
                printToAll(--[[ui:hunt.recoveredFreePeoplesActionDie]]"Free Peoples Action Die recovered from the Hunt Box.", { 0.4, 0.4, 1 })
                leave_object.setGMNotes("")
            elseif die == "Vilya" then
                printToAll(--[[ui:hunt.removedVilyaActionDie]]"Vilya Action Die removed from the Hunt Box.", { 0.4, 0.4, 1 })
                leave_object.setGMNotes("")
            elseif die == "Nenya" then
                if leave_object.getRotationValue() == "Character + Remove" then
                    printToAll(--[[ui:hunt.recoveredNenyaActionDie]]"Nenya Action Die recovered from the Hunt Box.", { 0.4, 0.4, 1 })
                else
                    printToAll(--[[ui:hunt.removedNenyaActionDie]]"Nenya Action Die removed from the Hunt Box.", { 0.4, 0.4, 1 })
                end

                leave_object.setGMNotes("")
            elseif die == "Narya" then
                if leave_object.getRotationValue() == "Character" then
                    printToAll(--[[ui:hunt.recoveredNaryaActionDie]]"Narya Action Die recovered from the Hunt Box.", { 0.4, 0.4, 1 })
                else
                    printToAll(--[[ui:hunt.removedNaryaActionDie]]"Narya Action Die removed from the Hunt Box.", { 0.4, 0.4, 1 })
                end

                leave_object.setGMNotes("")
            end
        elseif handColors[zone.getGUID()] then
            CheckHandLimit({ HandID = zone.getGUID(), HandColor = handColors[zone.getGUID()] })
        elseif zone.getGUID() == "128335" then -- fellowship card zone
            -- not actively searching the fellowship?
            if not SearchingFellowship then
                -- card and and fellowship tag
                if
                    leave_object.type == "Card" and leave_object.getGUID() ~= IDsBase.Cards.RingBearers and
                    string.find(leave_object.getDescription(), "Fellowship;") ~= nil
                then
                    leave_object.setDescription(string.gsub(leave_object.getDescription(), "Fellowship;", ""))
                    FellowshipMenu()
                end
            end
        end
    end
end

function onObjectLeaveContainer(Container, Leave_Object)
    if Scripting then
        if
            Container.getGUID() == "8c377e" or Container.getGUID() == "6508fd" or Container.getGUID() == "6d8b6f" or
            Container.getGUID() == "f429d8"
        then -- SP Event Decks
            Leave_Object.clearButtons()
            Leave_Object.createButton(
                {
                    click_function = "DiscardCard",
                    function_owner = Global,
                    label = "x",
                    position = { -0.875, 0.2, 1.4 },
                    width = 150,
                    height = 100,
                    font_size = 100,
                    color = { 1, 0.5, 0.5 },
                    font_color = { 0, 0, 0 },
                    tooltip = --[[ui:hand.discard]]"Discard"
                }
            )
        elseif
            Container.getGUID() == "240819" or Container.getGUID() == "ba06c3" or Container.getGUID() == "992fc5" or
            Container.getGUID() == "d3fdbc"
        then -- FPP Event Decks
            Leave_Object.clearButtons()
            Leave_Object.createButton(
                {
                    click_function = "DiscardCard",
                    function_owner = Global,
                    label = "x",
                    position = { -0.875, 0.2, 1.4 },
                    width = 150,
                    height = 100,
                    font_size = 100,
                    color = { 0.5, 0.5, 1 },
                    font_color = { 0, 0, 0 },
                    tooltip = --[[ui:hand.discard]]"Discard"
                }
            )
        elseif Container.getGUID() == "f8a472" then -- SP Faction Deck
            Leave_Object.clearButtons()
            Leave_Object.createButton(
                {
                    click_function = "DiscardCard",
                    function_owner = Global,
                    label = "x",
                    position = { -0.875, 0.2, 1.4 },
                    width = 150,
                    height = 100,
                    font_size = 100,
                    color = { 1, 0.5, 0.5 },
                    font_color = { 0, 0, 0 },
                    tooltip = --[[ui:hand.discard]]"Discard"
                }
            )
        elseif Container.getGUID() == "6897dc" then -- FPP Faction Deck
            Leave_Object.clearButtons()
            Leave_Object.createButton(
                {
                    click_function = "DiscardCard",
                    function_owner = Global,
                    label = "x",
                    position = { -0.875, 0.2, 1.4 },
                    width = 150,
                    height = 100,
                    font_size = 100,
                    color = { 0.5, 0.5, 1 },
                    font_color = { 0, 0, 0 },
                    tooltip = --[[ui:hand.discard]]"Discard"
                }
            )
        end
    end
end

function onObjectSearchEnd(Object, PlayerColor)
    if Object.getGUID() == "002387" then
        Object.shuffle()
        printToAll(--[[ui:hunt.shuffle]]"Shuffling Hunt Pool")
    elseif Object.getGUID() == "043c9c" then
        Object.shuffle()
        printToAll(--[[ui:misc.shuffle]]"Shuffling Companion Random Pool")
    end
end

-- {Dice=Object,Value="Eye"}
function SetDiceFace(Params)
    -- if object is a die and has the specified face, then rotates to it, otherwise does nothing
    if Params.Dice ~= nil then
        if Params.Dice.type == "Dice" then
            for _, FF in pairs(Params.Dice.getRotationValues()) do
                if string.find(FF.value, Params.Value) ~= nil then
                    if not CompactMode and string.find(Params.Dice.getDescription(), "FreePeoples;") ~= nil then
                        Params.Dice.setRotationSmooth(
                            { FF.rotation[1], FF.rotation[2] + 180, FF.rotation[3] },
                            false,
                            false
                        )
                    else
                        Params.Dice.setRotationSmooth(FF.rotation, false, false)
                    end

                    break
                end
            end
        end
    end
end

function RefreshHandLimits()
    for guid, color in pairs(handColors) do
        CheckHandLimit({ HandID = guid, HandColor = color })
    end
end

function SetRulesWarnings(params)
    if RulesWarnings == params.enabled then return end
    RulesWarnings = params.enabled
    RefreshHandLimits()
end

-- {HandID="",HandColor=""}
function CheckHandLimit(Params)
    local panel = getObjectFromGUID(GamePanelID)
    local hand = getObjectFromGUID(Params.HandID)
    if not panel or not hand then return end

    hand.clearButtons()
    -- Phase 1 includes manual draws and several consecutive player menus.
    if not RulesWarnings or Phase == 1 then return end

    local sharedSide = panel.call("IsTeamPlayer", { color = Params.HandColor })
    local EventLimit = sharedSide and 4 or 6
    local FactionLimit = sharedSide and 3 or 4
    local EventCount = 0
    local FactionCount = 0
    local AlertText = ""

    -- check hand limit
    for _, Obj in pairs(hand.getObjects()) do
        if Obj.type == "Card" then
            if string.find(Obj.getDescription(), "Event;") ~= nil then
                EventCount = EventCount + 1
            elseif string.find(Obj.getDescription(), "Faction;") ~= nil then
                FactionCount = FactionCount + 1
            end
        end
    end

    -- check for alert
    if EventCount > EventLimit then
        AlertText =
            --[[text:hand.eventLimit]]"Discard " .. (EventCount - EventLimit) .. " Event Card(s) (In Hand: " .. EventCount .. ", Limit: " .. EventLimit .. ")"--[[/text]]
    end

    if FactionCount > FactionLimit then
        AlertText =
            AlertText ..
            --[[text:hand.factionLimit]]"\nDiscard " .. (FactionCount - FactionLimit) .. " Faction Card(s) (In Hand: " .. FactionCount .. ", Limit: " .. FactionLimit .. ")"--[[/text]]
    end

    -- display alert?
    if AlertText ~= "" then
        local TextColor = { 1, 1, 0, 0.9 }
        if Params.HandColor == "Red" then
            TextColor = { 1, 0, 0, 0.9 }
        elseif Params.HandColor == "Blue" then
            TextColor = { 0, 0, 1, 0.9 }
        elseif Params.HandColor == "Green" then
            TextColor = { 0, 1, 0, 0.9 }
        end

        hand.createButton(
            {
                click_function = "Nothing",
                function_owner = Global,
                label = --[[ui:misc.hand]]"HAND LIMIT EXCEEDED!",
                position = { 0.002, 0, 3.002 },
                scale = { 0.25, 1, 1 },
                rotation = { 0, 180, 0 },
                width = 0,
                height = 0,
                font_size = 150,
                font_color = { 0, 0, 0, 0.9 }
            }
        )
        hand.createButton(
            {
                click_function = "Nothing",
                function_owner = Global,
                label = AlertText,
                position = { 0.002, 0, 2.502 },
                scale = { 0.25, 1, 1 },
                rotation = { 0, 180, 0 },
                width = 0,
                height = 0,
                font_size = 75,
                font_color = { 0, 0, 0, 0.9 }
            }
        )
        hand.createButton(
            {
                click_function = "Nothing",
                function_owner = Global,
                label = --[[ui:misc.hand]]"HAND LIMIT EXCEEDED!",
                position = { 0, 0.002, 3 },
                scale = { 0.25, 1, 1 },
                rotation = { 0, 180, 0 },
                width = 0,
                height = 0,
                font_size = 150,
                font_color = TextColor
            }
        )
        hand.createButton(
            {
                click_function = "Nothing",
                function_owner = Global,
                label = AlertText,
                position = { 0, 0.002, 2.5 },
                scale = { 0.25, 1, 1 },
                rotation = { 0, 180, 0 },
                width = 0,
                height = 0,
                font_size = 75,
                font_color = TextColor
            }
        )
    end
end

-- {ID = "", BagID = "", Name = "", Description = ""}
function RemoveObjectFromGame(Params)
    if Params.ID == nil then
        Params.ID = ""
    end

    if Params.BagID == nil then
        Params.BagID = ""
    end

    if Params.Name == nil then
        Params.Name = ""
    end

    if Params.Description == nil then
        Params.Description = ""
    end

    if Params.Logs == nil then
        Params.Logs = false
    end

    local GraveObj = getObjectFromGUID("416864")
    local Obj = Params.BagID == "" and Params.ID ~= "" and getObjectFromGUID(Params.ID) or nil
    if Obj ~= nil then
        if Params.Logs then
            print("Removing Object:", Params.ID, " ", Obj.getName())
        end
        GraveObj.putObject(Obj)
        return true
    end

    local bagObj = Params.BagID ~= "" and getObjectFromGUID(Params.BagID) or nil
    if bagObj ~= nil and (bagObj.type == "Deck" or bagObj.type == "Bag") then
        local bagObjects = bagObj.getObjects()
        for _, Item in pairs(bagObjects) do
            if
                (Params.ID == "" or Params.ID == Item.guid) and (Params.Name == "" or Params.Name == Item.name) and
                (Params.Description == "" or string.find(Item.description, Params.Description) ~= nil)
            then
                local FoundObj = bagObj.takeObject({ guid = Item.guid })
                if not FoundObj then return false end
                if Item.name ~= FoundObj.getName() then
                    print("Found Object with same id - ", Item.name, "/", FoundObj.getName())
                end
                if Params.Logs then
                    print("Removing Item:", Item.guid, " ", Item.name, "/", FoundObj.getGUID(), ":", FoundObj.getName(),
                        " from Container:", bagObj.getGUID())
                end
                GraveObj.putObject(FoundObj)
                return true, Item.name
            end
        end
    end

    if Params.ID ~= "" or Params.BagID ~= "" or Params.Name == "" then
        return false
    end

    for _, Obj in pairs(getAllObjects()) do
        if
            Obj.getName() == Params.Name and
            (Params.Description == "" or string.find(Obj.getDescription(), Params.Description) ~= nil)
        then
            if Params.Logs then
                print("Removing Object::", Params.Name, "/", Obj.getGUID(), ":", Obj.getName())
            end
            GraveObj.putObject(Obj)
            return true
        end
    end
    return false
end

--{Name="",FromLocation="",ToLocation="",Smooth=true,Position={x,y,z},Rotation={x,y,z}}
function PositionUnit(Params)
    local Result = false
    if Params.Smooth == nil then
        Params.Smooth = false
    end

    for O, Obj in pairs(getAllObjects()) do
        if (Params.RingBearers and isRingFigure(Obj)) or
            (Params.Role and figureRole(Obj) == Params.Role) or
            (Params.Unit and unitRole(Obj.getDescription()) == Params.Unit) or
            (not Params.Unit and not Params.Role and not Params.RingBearers and Obj.getName() == Params.Name) then
            -- print("Found:",Obj.getName(),";'",Obj.getGMNotes(),"'")
            if Obj.getGMNotes() == "Region:" .. Params.FromLocation .. ";" then
                printToAll(
                    --[[text:misc.move]]"Moving " .. mapCaption(Params.Name) .. " from " .. mapCaption(Params.FromLocation) .. " to " .. mapCaption(Params.ToLocation) .. "."--[[/text]]
                )
                if Params.Smooth then
                    Obj.setPositionSmooth(Params.Position, false, false)
                    if Params.Rotation ~= nil then
                        Obj.setRotationSmooth(Params.Rotation, false, false)
                    end
                else
                    Obj.setPosition(Params.Position)
                    if Params.Rotation ~= nil then
                        Obj.setRotation(Params.Rotation)
                    end
                end

                Obj.setGMNotes("Region:" .. Params.ToLocation .. ";")
                Result = true
                break
            end
        end
    end

    if not Result then
        printToAll(
            --[[text:misc.failed]]"Failed to move " .. mapCaption(Params.Name) .. " from " .. mapCaption(Params.FromLocation) .. " to " .. mapCaption(Params.ToLocation) .. "!"--[[/text]],
            { 1, 0.75, 0.5 }
        )
    end

    return Result
end

function MoveUnit(UnitName, ID1, ID2, ID3, ID4, FromLocation, ToLocation, ToPosition)
    local UnitObj = getObjectFromGUID(ID1)
    if UnitObj == nil then
        UnitObj = getObjectFromGUID(ID2)
    end

    if UnitObj == nil then
        UnitObj = getObjectFromGUID(ID3)
    end

    if UnitObj == nil then
        UnitObj = getObjectFromGUID(ID4)
    end

    if UnitObj ~= nil then
        printToAll(--[[text:misc.moveUnit]]"Moving " .. mapCaption(UnitName) .. " from " .. mapCaption(FromLocation) .. " to " .. mapCaption(ToLocation) .. "."--[[/text]])
        UnitObj.setPositionSmooth(ToPosition, false, true)
        UnitObj.setGMNotes("Region:" .. ToLocation .. ";")
    else -- uhoh, could not find unit
        printToAll(--[[text:misc.failUnit]]"Failed to move " .. mapCaption(UnitName) .. " from " .. mapCaption(FromLocation) .. " to " .. mapCaption(ToLocation) .. "!"--[[/text]])
    end
end

-- player=""
function ShuffleHand(Params)
    if true then
        return true
    end

    -- Code by SuperSpitzi
    function SubShuffle(j)
        for i = #j, 2, -1 do
            local n = math.random(i)
            j[i], j[n] = j[n], j[i]
        end

        return j
    end

    local HandObj = Player[Params.player].getHandObjects()
    if #HandObj > 0 then
        local Card = {}
        for i, j in pairs(HandObj) do
            Card[i] = j.getPosition()
        end

        local shuffledObj = SubShuffle(HandObj)
        local shuffledCard = SubShuffle(Card)
        for i, j in pairs(shuffledObj) do
            j.setPosition(shuffledCard[i])
        end
    end
end

-- {Text="",Var="",Default=""}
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

-- {Text="",Tag=""} return the new text string.
function RemoveTag(Params)
    if Params.Text == nil then
        return ""
    end

    local TagString = string.match(Params.Text, Params.Tag .. ":.-;")
    if TagString == nil then
        return Params.Text
    else
        return string.gsub(Params.Text, TagString, "")
    end
end

-- {Text="",Tag="",Value=""}  return the new text string.
function UpdateTag(Params)
    if Params.Tag == nil then
        Params.Tag = Params.Var
    end

    local TagString = string.match(Params.Text, Params.Tag .. ":.-;")
    if TagString == nil then
        return Params.Text .. Params.Tag .. ":" .. Params.Value .. ";"
    else
        return string.gsub(Params.Text, TagString, Params.Tag .. ":" .. Params.Value .. ";")
    end
end

-- {ID=#}
function PlaySound(Params)
    if not Mute and getObjectFromGUID(SoundCubeID) ~= nil then
        getObjectFromGUID(SoundCubeID).AssetBundle.playTriggerEffect(Params.ID)
    end
end

local function movementTextColor(color)
    if color == "Black" then return { 0.85, 0.87, 0.92 } end
    return color
end

-- {UnitObj=Obj,Event="Load",Color="",Info=collision_info}  Load|Pickup|Drop|Collide|Destroy
function UnitEvent(Params)
    local role = figureRole(Params.UnitObj)
    if Scripting then
        local UnitNation = GetNationFromText(Params.UnitObj.getDescription())
        local Side = GetSideFromText(UnitNation)
        if Params.Event == "Load" then
            -- 3D eagles?
            if string.find(Params.UnitObj.getDescription(), "3D;Eagles;") ~= nil then
                Params.UnitObj.setPositionSmooth(
                    {
                        Params.UnitObj.getPosition().x,
                        Params.UnitObj.getPosition().y + 2,
                        Params.UnitObj.getPosition().z,
                        false,
                        true
                    }
                )
            end

            Params.UnitObj.setGMNotes("Region:" .. GetGridRegion({ Position = Params.UnitObj.getPosition() }) .. ";")
        elseif Params.Event == "Pickup" then
            Params.UnitObj.setVar("PickedUp", true)
            Params.UnitObj.setGMNotes("Region:" .. GetGridRegion({ Position = Params.UnitObj.getPosition() }) .. ";")
        elseif Params.Event == "Drop" then
            if Params.UnitObj.getVar("PickedUp") then
                Params.UnitObj.setVar("PickedUp", false)
                -- remove picked up flag.
                local LastRegion =
                    ReadTag({ Text = Params.UnitObj.getGMNotes(), Var = "Region", Default = "out of play" })
                local Region = GetGridRegion({ Position = Params.UnitObj.getPosition() })
                -- if unit changed regions
                if Region ~= LastRegion then
                    -- if dropped into play
                    if
                        Region ~= "" and Params.UnitObj.getPosition().x < BoardX and
                        Params.UnitObj.getPosition().x > -BoardX and
                        Params.UnitObj.getPosition().z < BoardZ and
                        Params.UnitObj.getPosition().z > -BoardZ
                    then
                        -- sound effect?
                        if unitRole(Params.UnitObj.getDescription()) == "Nazgul" then
                            local Scream = getObjectFromGUID("c35be9").getVar("Scream")
                            if Scream == "Never" then
                                -- do not scream please.
                            elseif Scream == "Always" then
                                -- scream
                                PlaySound({ ID = 8 })
                            elseif Region ~= "Nazgul Reinforcements" and LastRegion == "Nazgul Reinforcements" then
                                PlaySound({ ID = 8 })
                                -- scream
                            end
                        elseif Region == "Mount Doom 1" and isRingFigure(Params.UnitObj) then
                            PlaySound({ ID = 7 })
                            -- cracks of doom.
                            broadcastToAll(--[[ui:hunt.rebuild]]"Reminder: Rebuild the Hunt Pool for the Mordor Track.", { 1, 1, 0 })
                        elseif Region == "Crack of Doom" and isRingFigure(Params.UnitObj) then
                            if not getObjectFromGUID("abe1b3").call("CheckCorruptionVictory") then
                                -- ring destroyed!
                                broadcastToAll(
                                    --[[ui:misc.light]]"Free Peoples Victory Detected!\n(The One Ring was destroyed)",
                                    { 1, 1, 0 }
                                )
                                PlaySound({ ID = 39 })
                            end
                        elseif LastRegion == "" and Region ~= "" then
                            if role == "GandalfTheWhite" then
                                -- i've been sent back
                                PlaySound({ ID = 9 })
                            elseif role == "Aragorn" then
                                -- stand!
                                PlaySound({ ID = 31 })
                            elseif role == "Gollum" then
                                -- gollum
                                PlaySound({ ID = 14 })
                            elseif role == "Smeagol" then
                                -- smeagol
                                PlaySound({ ID = 16 })
                            elseif role == "LadyGaladriel" then
                                -- task
                                PlaySound({ ID = 30 })
                            elseif role == "LordElrond" then
                                -- unite
                                PlaySound({ ID = 29 })
                            elseif role == "TreeBeard" then
                                -- no curse
                                PlaySound({ ID = 34 })
                            elseif role == "Saruman" then
                                -- A new power
                                PlaySound({ ID = 10 })
                            elseif (role == "TheWitchKing" or role == "TheWitchKingCotR") then
                                -- break him
                                PlaySound({ ID = 25 })
                            elseif (role == "TheMouthOfSauron" or role == "TheMouthOfSauronBN") then
                                -- welcome
                                PlaySound({ ID = 27 })
                            elseif role == "TheBalrog" then
                                -- roar!
                                PlaySound({ ID = 28 })
                            elseif role == "Gothmog" then
                                -- fear
                                PlaySound({ ID = 26 })
                            elseif role == "Ugluk" then
                                -- ugluk
                                PlaySound({ ID = 54 })
                            elseif role == "TheShadowOfMirkwood" then
                                -- vampire king
                                PlaySound({ ID = 53 })
                            elseif role == "TheBlackSerpent" then
                                PlaySound({ ID = 52 })
                                -- black serpent
                            end
                            -- if character from out of play
                        end
                        -- if sound effect?
                        -- companion removed from fellowship?
                        if
                            LastRegion == "Fellowship Box" and
                            string.find(Params.UnitObj.getDescription(), "Companion;") ~= nil
                        then
                            SeparateCompanionFromFellowship(role, Params.UnitObj)
                        elseif
                            Region == "Fellowship Box" and
                            string.find(Params.UnitObj.getDescription(), "Companion;") ~= nil
                        then
                            -- return companion to fellowship
                            ReturnCompanionToFellowship(Params.UnitObj)
                        end

                        -- Validate Movement depending on unit type: Nazgul, Companion, Minion, Leader or Army Unit
                        function ValidateMoveCoroutine()
                            if Regions[Region].Type == "Region" then
                                local RegionNation = Regions[Region].Nation
                                -- rename to match for comparison.
                                if RegionNation == "Southron/Easterling" then
                                    RegionNation = "Haradrim"
                                end

                                -- tally units in this region
                                local AllyArmyCount = 0
                                local EnemyArmyCount = 0
                                for O, Obj in pairs(getAllObjects()) do
                                    if string.find(Obj.getGMNotes(), "Region:" .. Region .. ";") ~= nil then
                                        if
                                            string.find(Obj.getDescription(), "Regular;") ~= nil or
                                            string.find(Obj.getDescription(), "Elite;") ~= nil
                                        then
                                            if string.find(Obj.getDescription(), Side .. ";") ~= nil then
                                                AllyArmyCount = AllyArmyCount + 1
                                            else
                                                EnemyArmyCount = EnemyArmyCount + 1
                                            end
                                        end
                                    end
                                end

                                coroutine.yield(0)
                                -- what type of unit?
                                if role == "Saruman" then
                                    if Region ~= "Orthanc" then
                                        broadcastToAll(--[[ui:misc.stay]]"Warning: Saruman can never leave Orthanc.", { 1, 1, 0 })
                                    end
                                elseif
                                    unitRole(Params.UnitObj.getDescription()) == "Nazgul" or
                                    (role == "TheWitchKing" or role == "TheWitchKingCotR")
                                then
                                    -- Nazgul cannot enter region with a stronghold controlled by FP unless it is besieged
                                    if
                                        Regions[Region].Settlement == "Stronghold" and
                                        Regions[Region].Control == "FreePeoples" and
                                        AllyArmyCount < 1
                                    then
                                        printToAll(
                                            --[[ui:map.nazgul]]"Reminder: Nazgul cannot enter a Region with a Stronghold controlled by the Free Peoples unless it is besieged.",
                                            { 1, 1, 0 }
                                        )
                                    end
                                elseif not role and UnitNation ~= "" and UnitNation ~= nil then
                                    coroutine.yield(0)
                                    -- regular or elite army unit?
                                    if
                                        string.find(Params.UnitObj.getDescription(), "Regular;") ~= nil or
                                        string.find(Params.UnitObj.getDescription(), "Elite;") ~= nil
                                    then
                                        AllyArmyCount = AllyArmyCount + 1 -- include this unit in the stack count.
                                        if Params.Color ~= nil then
                                            printToAll(--[[text:misc.stack]]"(Army Stack Count: " .. AllyArmyCount .. ")"--[[/text]], movementTextColor(Params.Color))
                                        else
                                            printToAll(--[[text:misc.stack]]"(Army Stack Count: " .. AllyArmyCount .. ")"--[[/text]])
                                        end
                                    end

                                    if AllyArmyCount > 10 then
                                        broadcastToAll(
                                            --[[text:map.stack]]"Warning: Army stacking limit of 10 exceeded at " .. mapCaption(Region) .. "."--[[/text]],
                                            { 1, 1, 0 }
                                        )
                                    end

                                    -- crossed into another nation?
                                    if RegionNation ~= UnitNation and RegionNation ~= "" then
                                        -- entered a different nation, and not at war?
                                        if not PoliticalTrack[UnitNation].AtWar then
                                            broadcastToAll(
                                                --[[text:misc.border]]"Warning: A " .. mapCaption(UnitNation) .. " Unit entered another nation (" .. mapCaption(RegionNation) .. "), but is not yet At War."--[[/text]],
                                                { 1, 1, 0 }
                                            )
                                        elseif not PoliticalTrack[RegionNation].Active then
                                            if
                                                (UnitNation == "Haradrim" or UnitNation == "Isengard" or
                                                    UnitNation == "Sauron") and
                                                Regions[Region].Side == "FreePeoples" or
                                                (UnitNation == "Elves" or UnitNation == "Dwarves" or
                                                    UnitNation == "North" or
                                                    UnitNation == "Rohan" or
                                                    UnitNation == "Gondor") and
                                                Regions[Region].Side == "Shadow"
                                            then
                                                broadcastToAll(
                                                    --[[ui:misc.activation]]"Reminder: Entering an opposing Nation's border usually Activates them.",
                                                    { 1, 1, 0 }
                                                )
                                            end
                                        end
                                    end
                                end
                            end
                            -- if (dropped into Region)
                            coroutine.yield(0)
                            return 1
                        end

                        if RulesWarnings and Regions[Region] ~= nil then
                            startLuaCoroutine(Global, "ValidateMoveCoroutine")
                        end
                    else -- dropped out of play
                        if role == "GandalfTheGrey" then
                            PlaySound({ ID = 6 })
                            -- sorrow
                        end
                    end
                    -- if dropped into play
                end
                -- if Region ~= LastRegion
                if LastRegion == "" then
                    LastRegion = "out of play"
                end

                if Region == "" then
                    Region = "out of play"
                end

                -- update notes
                Params.UnitObj.setGMNotes("Region:" .. Region .. ";")
                if Params.Color ~= nil then
                    printToAll(
                        --[[text:fellowship.playerMove]]"\n" ..
                        mapCaption(Params.Color) ..
                        " Player moved " ..
                        Params.UnitObj.getName() .. " from " .. mapCaption(LastRegion) .. " to " .. mapCaption(Region) .. "."--[[/text]],
                        movementTextColor(Params.Color)
                    )
                else
                    printToAll(
                        --[[text:fellowship.move]]"\n" .. Params.UnitObj.getName() .. " moved from " .. mapCaption(LastRegion) .. " to " .. mapCaption(Region) .. "."--[[/text]]
                    )
                end
            end
        elseif Params.Event == "Collide" then
        elseif Params.Event == "Destroy" then
        end
    end
end

-- {ArmyObj=Obj,Event="Load",Color="",Info=collision_info}  Load|Pickup|Drop|Collide|Destroy
function ArmyEvent(Params)
    if Scripting then
        local UnitNation = GetNationFromText(Params.ArmyObj.getDescription())
        local Side = GetSideFromText(UnitNation)
        if Params.Event == "Load" then
            Params.ArmyObj.setGMNotes("Region:" .. GetGridRegion({ Position = Params.ArmyObj.getPosition() }) .. ";")
        elseif Params.Event == "Pickup" then
            Params.ArmyObj.setVar("PickedUp", true)
            Params.ArmyObj.setGMNotes("Region:" .. GetGridRegion({ Position = Params.ArmyObj.getPosition() }) .. ";")
        elseif Params.Event == "Drop" then
            if Params.ArmyObj.getVar("PickedUp") then
                Params.ArmyObj.setVar("PickedUp", false)
                -- remove picked up flag.
                local LastRegion =
                    ReadTag({ Text = Params.ArmyObj.getGMNotes(), Var = "Region", Default = "out of play" })
                local Region = GetGridRegion({ Position = Params.ArmyObj.getPosition() })
                -- if unit changed regions
                if Region ~= LastRegion then
                    -- if dropped into play
                    if
                        Region ~= "" and Params.ArmyObj.getPosition().x < BoardX and
                        Params.ArmyObj.getPosition().x > -BoardX and
                        Params.ArmyObj.getPosition().z < BoardZ and
                        Params.ArmyObj.getPosition().z > -BoardZ
                    then
                        -- allies in this region?
                    end
                    -- if dropped into play
                end

                if LastRegion == "" then
                    LastRegion = "out of play"
                end

                if Region == "" then
                    Region = "out of play"
                end

                -- update notes
                Params.ArmyObj.setGMNotes("Region:" .. Region .. ";")
                if Params.Color ~= nil then
                    printToAll(
                        --[[text:army.playerMove]]"\n" ..
                        mapCaption(Params.Color) ..
                        " Player moved " ..
                        Params.ArmyObj.getName() .. " from " .. mapCaption(LastRegion) .. " to " .. mapCaption(Region) .. "."--[[/text]],
                        movementTextColor(Params.Color)
                    )
                else
                    printToAll(
                        --[[text:army.move]]"\n" .. Params.ArmyObj.getName() .. " moved from " .. mapCaption(LastRegion) .. " to " .. mapCaption(Region) .. "."--[[/text]]
                    )
                end
            end
        elseif Params.Event == "Collide" then
        elseif Params.Event == "Destroy" then
        end
    end
end

-- {MarkerObj=Obj,Event="Load",Color="",Info=collision_info}  Load|Pickup|Drop|Collide|Destroy
function SettlementControlMarkerEvent(Params)
    if not Scripting then
        return
    end

    local Region = GetGridRegion({ Position = Params.MarkerObj.getPosition() })
    local Control = ReadTag({ Text = Params.MarkerObj.getGMNotes(), Var = "Control", Default = "" })

    if Region == "" then
        return
    end

    Params.MarkerObj.setName(mapCaption(Region))
    Params.MarkerObj.setDescription(
        "SettlementControlMarker;" .. Regions[Region].Settlement .. ";" .. Regions[Region].Side .. ";"
    )
    Regions[Region].Control = GetControlMarkerSide(Params.MarkerObj)
    Params.MarkerObj.setGMNotes("Region:" .. Region .. ";Control:" .. Regions[Region].Control .. ";")

    if Params.Event == "Pickup" then
        Params.MarkerObj.setVar("PickedUp", true)
    elseif Params.Event == "Drop" then
        Params.MarkerObj.setVar("PickedUp", false)
    end

    -- Either event can arrive first. Compare with the last recorded side before updating the notes.
    if Params.Event == "Drop" or Params.Event == "Collide" then
        -- control changed?
        if Control ~= Regions[Region].Control then
            -- unconquered?
            if Regions[Region].Control == Regions[Region].Side then
                printToAll(
                    --[[text:map.freed]]"\n" .. mapCaption(Region) .. " is under " .. mapCaption(Regions[Region].Control) .. " control (Unconquered)."--[[/text]]
                )
            else
                printToAll(--[[text:map.taken]]"\n" .. mapCaption(Region) .. " is under " .. mapCaption(Regions[Region].Control) .. " control (Conquered)."--[[/text]])
            end

            UpdateHelmsDeepControl(Region)

            -- re-calc victory points
            CalculateVictoryPoints()
        end
    end

end

function GetControlMarkerSide(ControlMarkerObject)
    local rotation = ControlMarkerObject.getRotation().z
    if rotation > 90 and rotation < 270 then
        return "Shadow"
    else
        return "FreePeoples"
    end
end

function CalculateVictoryPoints()
    -- calculate victory points for both sides
    VictoryPoints.FreePeoples = 0
    VictoryPoints.Shadow = 0
    for SCM, SCMObj in pairs(getAllObjects()) do
        if string.find(SCMObj.getDescription(), "SettlementControlMarker;") ~= nil then
            local region = Regions[settlementRegion(SCMObj)]
            if region and region.Control == "Shadow" and region.Side == "FreePeoples" then
                VictoryPoints.Shadow = VictoryPoints.Shadow + region.Points
            elseif region and region.Control == "FreePeoples" and region.Side == "Shadow" then
                VictoryPoints.FreePeoples = VictoryPoints.FreePeoples + region.Points
            end
        end
    end

    if VictoryPoints.FreePeoples == 0 then
        getObjectFromGUID("d0b340").setPositionSmooth({ -25.58, 1.01, -22.65 }, false, false)
    elseif VictoryPoints.FreePeoples >= 10 then
        getObjectFromGUID("d0b340").setPositionSmooth({ -7.2, 1.01, -22.65 }, false, false)
    else
        -- free peoples victory marker.
        getObjectFromGUID("d0b340").setPositionSmooth(
            { -23 + VictoryPoints.FreePeoples * 1.58, 1.01, -22.65 },
            false,
            false
        )
    end

    if VictoryPoints.Shadow == 0 then
        getObjectFromGUID("976dbc").setPositionSmooth({ -25.58, 1.01, -23.65 }, false, false)
    elseif VictoryPoints.Shadow >= 10 then
        getObjectFromGUID("976dbc").setPositionSmooth({ -7.2, 1.01, -23.65 }, false, false)
    else
        -- shadow victory marker.
        getObjectFromGUID("976dbc").setPositionSmooth({ -23 + VictoryPoints.Shadow * 1.58, 1.01, -23.65 }, false, false)
    end
end

local warSounds = {
    Dwarves = 24, Elves = 22, Gondor = 21, North = 23,
    Rohan = 20, Haradrim = 17, Isengard = 18, Sauron = 19
}

local function politicalLevel(z)
    if z >= 2.5 then return 3 end
    if z >= -1.2 then return 2 end
    if z >= -4.6 then return 1 end
    return 0
end

function PoliticalTokenEvent(Params)
    if not Scripting then return end

    local token = Params.TokenObj
    local nation = GetNationFromText(token.getDescription())
    local state = PoliticalTrack[nation]
    if not state or token.getGUID() ~= state.ID then return end

    local event = Params.Event
    if event == "Pickup" then
        token.setVar("PickedUp", true)
        return
    end

    local color = GetSideFromText(nation) == "FreePeoples" and { 0.5, 0.5, 1 } or { 1, 0.5, 0.5 }
    -- The face controls activation, independently of the space occupied on the track.
    if event == "Load" or event == "Collide" or event == "Drop" then
        local angle = token.getRotation().z
        local active = angle < 90 or angle > 270
        if state.Active ~= active then
            state.Active = active
            if event ~= "Load" then
                if active then
                    printToAll(--[[text:map.active]]mapCaption(nation) .. ": Activated!"--[[/text]], color)
                else
                    printToAll(--[[text:map.inactive]]mapCaption(nation) .. ": no longer Active."--[[/text]])
                end
            end
        end
    end

    if event == "Drop" and token.getVar("PickedUp") then
        token.setVar("PickedUp", false)
    elseif event ~= "Load" then
        return
    end

    local previous = state.Level
    state.Level = politicalLevel(token.getPosition().z)
    state.AtWar = state.Level == 0
    if event == "Load" then
        if state.AtWar then printToAll(--[[text:map.war]]mapCaption(nation) .. " is At War on the Political Track."--[[/text]], color) end
    elseif state.AtWar then
        printToAll(--[[text:map.atWar]]mapCaption(nation) .. " at War!"--[[/text]])
        if not state.Active then
            broadcastToAll(--[[text:map.warn]]"Warning: " .. mapCaption(nation) .. " was set to At-War, but was not Active yet."--[[/text]], { 1, 1, 0 })
        end
        if previous ~= state.Level then PlaySound({ ID = warSounds[nation] }) end
    elseif previous ~= state.Level then
        printToAll(--[[text:map.level]]mapCaption(nation) .. " moved on the Political Track from " .. previous .. " to " .. state.Level .. "."--[[/text]])
    end
end

-- Params: {ID = "", Name = "", Type = "", Position = {x,y,z}, Rotation = {x,y,z}, Smooth = true}
function MoveObject(Params)
    local Obj = nil
    if getObjectFromGUID(Params.ID) ~= nil then
        Obj = getObjectFromGUID(Params.ID)
    else
        if Params.Name == nil then
            Params.Name = ""
        end

        if Params.Type == nil then
            Params.Type = ""
        end

        for SO, SubObj in pairs(getAllObjects()) do
            if
                Params.Name ~= "" and SubObj.getName() == Params.Name and
                (Params.Type == "" or Params.Type == SubObj.type)
            then
                Obj = SubObj
                break
            end
        end
    end

    -- move the object if it was found
    if Obj ~= nil then
        if Params.Smooth == true then
            Obj.setPositionSmooth(Params.Position, false, false)
            if Params.Rotation ~= nil then
                Obj.setRotationSmooth(Params.Rotation, false, false)
            end
        else -- not smooth
            Obj.setPosition(Params.Position)
            if Params.Rotation ~= nil then
                Obj.setRotation(Params.Rotation)
            end
        end
    end
end

function StrongholdMenu(StrongholdObj)
    StrongholdObj.clearButtons()
    local FuncName = ""
    local ToolTip = ""
    if string.find(StrongholdObj.getDescription(), "Besieged;") ~= nil then
        StrongholdObj.createButton(
            {
                click_function = "StrongholdMenu",
                function_owner = Global,
                label = --[[ui:misc.siege]]"Besieged",
                position = { 0, 1.5, 0 },
                rotation = { 270, 0, 0 },
                scale = { 1, 1, 1 },
                width = 0,
                height = 0,
                font_size = 500,
                font_color = { 1, 1, 0, 0.95 }
            }
        )
        FuncName = "EndSiege"
        ButtonLabel = --[[text:map.end]]"End Siege: " .. StrongholdObj.getName()--[[/text]]
        ToolTip = --[[text:map.endTip]]"End Siege\n(" .. StrongholdObj.getName() .. ")"--[[/text]]
    else
        FuncName = "StartSiege"
        ButtonLabel = --[[text:map.start]]"Besiege: " .. StrongholdObj.getName()--[[/text]]
        ToolTip = --[[text:map.startTip]]"Retreat into Siege\n(" .. StrongholdObj.getName() .. ")"--[[/text]]
    end

    StrongholdObj.createButton(
        {
            click_function = FuncName,
            function_owner = Global,
            label = "",
            tooltip = ToolTip,
            position = { 0, 0.2, 0 },
            scale = { 1, 1, 1 },
            width = 1400,
            height = 1400,
            color = { 1, 1, 1, 0 }
        }
    )
    local DstObj = getObjectFromGUID(StrongholdObj.getGMNotes())
    if DstObj ~= nil then
        DstObj.clearButtons()
        DstObj.createButton(
            {
                click_function = FuncName,
                function_owner = Global,
                label = ButtonLabel,
                tooltip = ToolTip,
                position = { 2.1, 0, 0 },
                rotation = { 0, 270, 0 },
                scale = { 1, 1, 1 },
                width = 1800,
                height = 250,
                font_size = 125,
                color = { 1, 1, 1, 0.8 }
            }
        )
        if string.find(DstObj.getDescription(), "Shadow;") ~= nil and settlementRegion(StrongholdObj) ~= "Erebor" then
            DstObj.createButton(
                {
                    click_function = "StrongholdMenu",
                    function_owner = Global,
                    label = StrongholdObj.getName(),
                    position = { 0, 0.05, 2.2 },
                    scale = { 1, 1, 1 },
                    width = 0,
                    height = 0,
                    font_size = 250,
                    font_color = { 1, 1, 0 }
                }
            )
        end
    end
end

function StartSiege(StrongholdObject)
    function StartSiegeCoroutine()
        local SiegeSpots = nil
        local OriginObject = nil
        local DestinationObject = nil

        local IsStrongholdBox = string.find(StrongholdObject.getDescription(), "StrongholdBox;") ~= nil

        if IsStrongholdBox then
            OriginObject = getObjectFromGUID(StrongholdObject.getGMNotes())
            DestinationObject = StrongholdObject
        else
            OriginObject = StrongholdObject
            DestinationObject = getObjectFromGUID(StrongholdObject.getGMNotes())

            if DestinationObject == nil then
                -- get first open shadow stronghold dst
                if getObjectFromGUID("f994cb").getGMNotes() == "" then
                    DestinationObject = getObjectFromGUID("f994cb")
                    SiegeSpots = {
                        { -30.8, 1.5, -10.2 },
                        { -32,   1.5, -9.15 },
                        { -30.8, 1.5, -9.15 },
                        { -29.5, 1.5, -9.15 },
                        { -32,   1.5, -10.2 },
                        { -29.5, 1.5, -10.2 },
                        { -32,   1.5, -11.25 },
                        { -30.8, 1.5, -11.25 },
                        { -29.5, 1.5, -11.25 }
                    }
                elseif getObjectFromGUID("f84976").getGMNotes() == "" then
                    DestinationObject = getObjectFromGUID("f84976")
                    SiegeSpots = {
                        { -30.8, 1.5, -14.1 },
                        { -32,   1.5, -13 },
                        { -30.8, 1.5, -13 },
                        { -29.5, 1.5, -13 },
                        { -32,   1.5, -14.1 },
                        { -29.5, 1.5, -14.1 },
                        { -32,   1.5, -15.2 },
                        { -30.8, 1.5, -15.2 },
                        { -29.5, 1.5, -15.2 }
                    }
                else -- none available
                    printToAll(--[[ui:map.full]]"No available Shadow Strongholds.", { 1, 1, 0 })
                end
            end
        end

        if OriginObject ~= nil and DestinationObject ~= nil then
            if SiegeSpots == nil then
                SiegeSpots = OriginObject.getTable("SiegeSpots")
            end

            -- inventory region
            local Side = ""
            local Units = {}
            local ArmyCount = 0

            -- which size controls the stronghold? (look for the matching marker).
            for _, Obj in pairs(getAllObjects()) do
                if
                    string.find(Obj.getDescription(), "SettlementControlMarker;") ~= nil and
                    settlementRegion(Obj) == settlementRegion(OriginObject)
                then
                    Side = GetControlMarkerSide(Obj)
                    break
                end
            end

            coroutine.yield(0)
            if Side ~= "" then
                -- inventory units in the region
                for _, Obj in pairs(getAllObjects()) do
                    -- is object in the correct region?
                    if
                        string.find(Obj.getGMNotes(), "Region:" .. settlementRegion(OriginObject) .. ";") ~= nil or
                        string.find(Obj.getGMNotes(), "Region:" .. settlementRegion(OriginObject) .. " Stronghold;") ~= nil
                    then
                        -- is object on the correct side?
                        if string.find(Obj.getDescription(), Side .. ";") ~= nil then
                            -- is it a unit, and if so, which type?  Looking for Regular;Elite;Leader;Character;Minion;
                            if
                                string.find(Obj.getDescription(), "Regular;") ~= nil or
                                string.find(Obj.getDescription(), "Elite;") ~= nil
                            then
                                ArmyCount = ArmyCount + 1
                                table.insert(Units, Obj.getGUID())
                            elseif
                                string.find(Obj.getDescription(), "Leader;") ~= nil or
                                string.find(Obj.getDescription(), "Character;") ~= nil or
                                string.find(Obj.getDescription(), "Minion;") ~= nil
                            then
                                table.insert(Units, Obj.getGUID())
                            end
                        end
                    end
                end

                -- must be 5 or less army units
                if #Units <= 0 then
                    printToAll(--[[text:map.empty]]"There are no Units to Retreat into Siege at " .. OriginObject.getName() .. "."--[[/text]],
                        { 1, 1, 0 })
                elseif ArmyCount <= 5 then
                    local Height = 1.5
                    local Index = 0
                    OriginObject.setDescription("Stronghold;Besieged;")
                    for U = 1, #Units do
                        Index = Index + 1
                        if Index > #SiegeSpots then
                            Index = 1
                            Height = Height + 1.5
                        end

                        local unit = getObjectFromGUID(Units[U])
                        -- Capture the return point before smooth movement starts.
                        local origin = unit.getPosition()
                        unit.setPositionSmooth(
                            { SiegeSpots[Index][1], Height, SiegeSpots[Index][3] },
                            false,
                            false
                        )
                        unit.setRotationSmooth({ 0, 90, 0 }, false, true)
                        -- if not already in the Stronghold region square
                        if
                            string.find(
                                unit.getGMNotes(),
                                "Region:" .. settlementRegion(OriginObject) .. " Stronghold;"
                            ) == nil
                        then
                            -- change Region to Stronghold Box and update return info
                            unit.setGMNotes(
                                "Region:" ..
                                settlementRegion(OriginObject) ..
                                " Stronghold;PX:" ..
                                string.format("%.3f", origin.x) ..
                                ";PZ:" ..
                                string.format("%.3f", origin.z) ..
                                ";"
                            )
                        end

                        coroutine.yield(0)
                    end

                    coroutine.yield(0)
                    OriginObject.setGMNotes(DestinationObject.getGUID())
                    DestinationObject.setGMNotes(OriginObject.getGUID())
                else -- too many army units.
                    printToAll(
                        --[[text:map.limit]]"Cannot Retreat into Siege at " ..
                        OriginObject.getName() .. " because there are more than 5 Army Units (" .. ArmyCount .. ")."--[[/text]],
                        { 1, 1, 0 }
                    )
                end
            else -- could not determine which side controls the stronghold
                print("Uhoh! Cannot find the Settlement Control Marker for: " .. settlementRegion(OriginObject) .. "!")
            end -- if side?
            StrongholdMenu(OriginObject)
        end

        return 1
    end

    startLuaCoroutine(Global, "StartSiegeCoroutine")
end

function EndSiege(StrongholdObj)
    function EndSiegeCoroutine()
        local SrcObj = nil
        local DstObj = nil
        -- src or dst?
        if string.find(StrongholdObj.getDescription(), "StrongholdBox;") ~= nil then
            SrcObj = getObjectFromGUID(StrongholdObj.getGMNotes())
            DstObj = StrongholdObj
        else -- must be src
            SrcObj = StrongholdObj
            DstObj = getObjectFromGUID(StrongholdObj.getGMNotes())
            if DstObj == nil then
                -- get first open shadow stronghold dst
                if getObjectFromGUID("f994cb").getGMNotes() == "" then
                    DstObj = getObjectFromGUID("f994cb")
                    SiegeSpots = {
                        { -30.8, 1.5, -10.2 },
                        { -32,   1.5, -9.15 },
                        { -30.8, 1.5, -9.15 },
                        { -29.5, 1.5, -9.15 },
                        { -32,   1.5, -10.2 },
                        { -29.5, 1.5, -10.2 },
                        { -32,   1.5, -11.25 },
                        { -30.8, 1.5, -11.25 },
                        { -29.5, 1.5, -11.25 }
                    }
                elseif getObjectFromGUID("f84976").getGMNotes() == "" then
                    DstObj = getObjectFromGUID("f84976")
                    SiegeSpots = {
                        { -30.8, 1.5, -14.1 },
                        { -32,   1.5, -13 },
                        { -30.8, 1.5, -13 },
                        { -29.5, 1.5, -13 },
                        { -32,   1.5, -14.1 },
                        { -29.5, 1.5, -14.1 },
                        { -32,   1.5, -15.2 },
                        { -30.8, 1.5, -15.2 },
                        { -29.5, 1.5, -15.2 }
                    }
                else -- none available
                    printToAll(--[[ui:map.none]]"Not Sieged.", { 1, 1, 0 })
                end
            end
        end

        if SrcObj ~= nil and DstObj ~= nil then
            -- ok to emerge if no enemy army units occupying
            local Side = ""
            local EnemyUnits = {}
            local SiegedUnits = {}
            -- which size controls the stronghold? (look for the matching marker).
            for O, Obj in pairs(getAllObjects()) do
                -- look for marker and units
                if
                    string.find(Obj.getDescription(), "SettlementControlMarker;") ~= nil and
                    settlementRegion(Obj) == settlementRegion(SrcObj)
                then
                    Side = GetControlMarkerSide(Obj)
                    break
                end
            end

            coroutine.yield(0)
            if Side ~= "" then
                -- inventory units in the region
                for O, Obj in pairs(getAllObjects()) do
                    -- Shadow Stronghold box region?
                    if string.find(Obj.getGMNotes(), "Region:Shadow Stronghold 1;") ~= nil then
                        Obj.setGMNotes(
                            "Region:" ..
                            settlementRegion(getObjectFromGUID(getObjectFromGUID("f994cb").getGMNotes())) .. " Stronghold;"
                        )
                    elseif string.find(Obj.getGMNotes(), "Region:Shadow Stronghold 2;") ~= nil then
                        Obj.setGMNotes(
                            "Region:" ..
                            settlementRegion(getObjectFromGUID(getObjectFromGUID("f84976").getGMNotes())) .. " Stronghold;"
                        )
                    end

                    -- what is the object's region?
                    if string.find(Obj.getGMNotes(), "Region:" .. settlementRegion(SrcObj) .. " Stronghold;") ~= nil then
                        -- sieged unit?
                        if
                            string.find(Obj.getDescription(), "Regular;") ~= nil or
                            string.find(Obj.getDescription(), "Elite;") ~= nil or
                            string.find(Obj.getDescription(), "Leader;") ~= nil or
                            string.find(Obj.getDescription(), "Character;") ~= nil or
                            string.find(Obj.getDescription(), "Minion;") ~= nil
                        then
                            table.insert(SiegedUnits, Obj.getGUID())
                        end
                    elseif string.find(Obj.getGMNotes(), "Region:" .. settlementRegion(SrcObj) .. ";") ~= nil then
                        -- enemy army unit?
                        if
                            string.find(Obj.getDescription(), Side .. ";") == nil and
                            (string.find(Obj.getDescription(), "Regular;") ~= nil or
                                string.find(Obj.getDescription(), "Elite;") ~= nil)
                        then
                            table.insert(EnemyUnits, Obj.getGUID())
                        end
                    end
                end

                -- no sieged units?
                if #SiegedUnits <= 0 then
                    SrcObj.setDescription("Stronghold;")
                elseif #EnemyUnits > 0 then
                    printToAll(
                        --[[text:map.enemy]]"Cannot End Siege of " ..
                        SrcObj.getName() .. ", because Enemy Army Units are still present (" .. #EnemyUnits .. ")."--[[/text]],
                        { 1, 1, 0 }
                    )
                else -- move sieged units back to board
                    SrcObj.setDescription("Stronghold;")
                    for U = 1, #SiegedUnits do
                        -- has return position?
                        local PX =
                            ReadTag({ Text = getObjectFromGUID(SiegedUnits[U]).getGMNotes(), Var = "PX", Default = "" })
                        local PZ =
                            ReadTag({ Text = getObjectFromGUID(SiegedUnits[U]).getGMNotes(), Var = "PZ", Default = "" })
                        if PX == "" or PZ == "" then
                            getObjectFromGUID(SiegedUnits[U]).setPositionSmooth(
                                { SrcObj.getPosition().x - 0.7 + U * 0.2, U * 1.5, SrcObj.getPosition().z - 0.7 },
                                false,
                                false
                            )
                        else
                            getObjectFromGUID(SiegedUnits[U]).setPositionSmooth(
                                { tonumber(PX), U * 1.5, tonumber(PZ) },
                                false,
                                false
                            )
                        end

                        getObjectFromGUID(SiegedUnits[U]).setGMNotes("Region:" .. settlementRegion(SrcObj) .. ";")
                    end

                    -- shadow stronghold?
                    if string.find(DstObj.getDescription(), "Shadow;") ~= nil and settlementRegion(SrcObj) ~= "Erebor" then
                        DstObj.setGMNotes("")
                        SrcObj.setGMNotes("")
                        DstObj.clearButtons()
                    end
                end
            else
                print("Uhoh! Cannot find the Settlement Control Marker for: " .. settlementRegion(SrcObj) .. "!")
            end

            coroutine.yield(0)
            StrongholdMenu(SrcObj)
        end

        return 1
    end

    startLuaCoroutine(Global, "EndSiegeCoroutine")
end

function DetectGuide()
    -- the guide should be the top card detected.  If no card is detected, look for a deck and return the top card
    local HighestY = 0
    -- id of the highest detected card.
    local HighestID = ""
    -- highest character level to determine if guide is valid.
    local HighestLevel = 0
    local CardLevel = 0

    for _, Obj in pairs(
        Physics.cast(
            {
                origin = { 32.9, 1, 20.0 },
                direction = { 0, 1, 0 },
                type = 3,
                size = { 1, 10, 1 },
                orientation = { 0, 0, 0 },
                max_distance = 0,
                debug = false
            }
        )
    ) do
        if Obj.hit_object.type == "Card" and (string.find(Obj.hit_object.getDescription(), "Companion;") ~= nil) then
            if Obj.hit_object.getPosition().y > HighestY then
                HighestY = Obj.hit_object.getPosition().y
                HighestID = Obj.hit_object.getGUID()
            end

            if getObjectFromGUID(HighestID) ~= nil then
                CardLevel =
                    tonumber(
                        ReadTag({ Text = getObjectFromGUID(HighestID).getDescription(), Var = "Level", Default = "0" })
                    )
            end

            if CardLevel > HighestLevel then
                HighestLevel = CardLevel
            end
        elseif Obj.hit_object.tag == "Deck" then
            if Obj.hit_object ~= nil then
                if Obj.hit_object.getQuantity() > 1 then
                    -- go through deck to find the highest level

                    for I, Item in pairs(Obj.hit_object.getObjects()) do
                        CardLevel = tonumber(ReadTag({ Text = Item.description, Var = "Level", Default = "0" }))
                        if CardLevel > HighestLevel then
                            HighestLevel = CardLevel
                        end
                    end
                end
            end
        end
    end

    Guide = ""
    GuideLevel = 0
    if getObjectFromGUID(HighestID) ~= nil then
        if IDsBase.CardCompanions[HighestID] and HighestID ~= IDsBase.Cards.RingBearers then
            Guide = HighestID
            GuideLevel =
                tonumber(ReadTag({ Text = getObjectFromGUID(HighestID).getDescription(), Var = "Level", Default = "0" }))
            -- printToAll("\n"..Guide.." (Level:"..GuideLevel..") is the Fellowship Guide.\n", {1,1,0})
            if Round ~= 0 and Guide ~= IDsBase.Cards.Smeagol and HighestLevel > GuideLevel and RulesWarnings then
                broadcastToAll(
                    --[[text:fellowship.level]]"Warning: There are Companions in the Fellowship with a higher level than the Guide.\n(The Guide should be Level: " ..
                    HighestLevel .. ")."--[[/text]],
                    { 1, 1, 0 }
                )
            end
        end
    end

    if Guide == "" and Round > 0 then
        printToAll(--[[ui:fellowship.warn]]"Warning: Could not determine the Fellowship Guide!", { 1, 1, 0 })
    end

    return Guide ~= "" and getObjectFromGUID(Guide).getName() or ""
end

local function ringCard()
    local card = getObjectFromGUID(IDsBase.Cards.RingBearers)
    if not card then printToAll(--[[ui:fellowship.missing]]"Missing Cards.RingBearers") end
    return card
end

function FellowshipMenu()
    if not ringCard() then return end
    SearchingFellowship = false
    local IDs = GetIDs()
    getObjectFromGUID(IDs.Cards.RingBearers).clearButtons()
    if CompactMode then
        getObjectFromGUID(IDs.Cards.RingBearers).createButton(
            {
                click_function = "SearchFellowship",
                function_owner = Global,
                label = --[[ui:fellowship.search]]"Search Fellowship",
                position = { 0, 0, 2 },
                rotation = { 0, 0, 0 },
                scale = { 0.5, 0.5, 0.5 },
                color = { 0.8, 0.8, 1 },
                font_color = { 0, 0, 0 },
                width = 1800,
                height = 400,
                font_size = 200,
                tooltip = --[[ui:fellowship.inspect]]"Search the Fellowship Cards."
            }
        )
        getObjectFromGUID(IDs.Cards.RingBearers).createButton(
            {
                click_function = "SearchFellowship",
                function_owner = Global,
                label = --[[ui:fellowship.search]]"Search Fellowship",
                position = { -37.5, 0, 16.7 },
                rotation = { 0, 0, 0 },
                scale = { 0.5, 0.5, 0.5 },
                color = { 0.8, 0.8, 1 },
                font_color = { 0, 0, 0 },
                width = 1800,
                height = 400,
                font_size = 200,
                tooltip = --[[ui:fellowship.inspect]]"Search the Fellowship Cards."
            }
        )
    else
        getObjectFromGUID(IDs.Cards.RingBearers).createButton(
            {
                click_function = "SearchFellowship",
                function_owner = Global,
                label = --[[ui:fellowship.search]]"Search Fellowship",
                position = { 0, 0, -2 },
                rotation = { 0, 0, 0 },
                scale = { 0.5, 0.5, 0.5 },
                color = { 0.8, 0.8, 1 },
                font_color = { 0, 0, 0 },
                width = 1800,
                height = 400,
                font_size = 200,
                tooltip = --[[ui:fellowship.inspect]]"Search the Fellowship Cards."
            }
        )
    end

    -- getObjectFromGUID(FellowshipRedZoneID).setPosition({36.5,-2,26.5})
    -- getObjectFromGUID(FellowshipYellowZoneID).setPosition({36.5,-2,26.5})
    -- inventory fellowship by counting figures
    local CompanionCount = 0
    for O, Obj in pairs(
        Physics.cast(
            {
                origin = { 27.6, 1, 20.0 },
                direction = { 0, 1, 0 },
                type = 3,
                size = { 3, 5, 9.5 },
                orientation = { 0, 0, 0 },
                max_distance = 0,
                debug = false
            }
        )
    ) do
        if
            (Obj.hit_object.type == "Figurine" or Obj.hit_object.type == "Tileset") and
            string.find(Obj.hit_object.getDescription(), "Character;") ~= nil
        then
            CompanionCount = CompanionCount + 1
        end
    end

    -- no more companions?
    if CompanionCount < 1 then
        MoveObject({ ID = GetIDs().Companions.Gollum, Type = "Figurine", Position = { 27.55, 2, 17.45 }, Rotation = { 0, 0, 0 } })
        MoveObject(
            { ID = IDsBase.Cards.Gollum, Type = "Card", Position = { 32.9, 2, 20.0 }, Rotation = { 0, 180, 0 } }
        )
        Guide = IDsBase.Cards.Gollum
        GuideLevel = 0
        CompanionCount = 1
    end

    DetectGuide()
    -- getObjectFromGUID(IDs.Cards.RingBearers).createButton({click_function="FellowshipMenu",function_owner=Global,label="Companions: "..CompanionCount,position={-2.4,0,1.9},rotation={0,0,0},scale={0.5,0.5,0.5},font_color={1,1,1},width=0,height=0,font_size=200})
    getObjectFromGUID(IDs.Cards.RingBearers).createButton(
        {
            click_function = "FellowshipMenu",
            function_owner = Global,
            label = tostring(CompanionCount),
            position = { -2.35, 0, -1.3 },
            rotation = { 0, 0, 0 },
            scale = { 0.5, 0.5, 0.5 },
            font_color = { 1, 1, 0.5 },
            width = 0,
            height = 0,
            font_size = 500,
            tooltip = --[[text:fellowship.size]]CompanionCount .. " Companions in the Fellowship."--[[/text]]
        }
    )
    getObjectFromGUID(IDs.Cards.RingBearers).createButton(
        {
            click_function = "FellowshipMenu",
            function_owner = Global,
            label = Guide ~= "" and getObjectFromGUID(Guide).getName() or "",
            position = { 1.4, 0, 0 },
            rotation = { 0, 90, 0 },
            scale = { 0.5, 0.5, 0.5 },
            font_color = { 1, 1, 1 },
            width = 0,
            height = 0,
            font_size = 200
        }
    )
end

function SearchFellowship(ButtonObj, PlayerColor)
    function SearchFellowshipCoroutine()
        if not ringCard() then return end
        SearchingFellowship = true
        local IDs = GetIDs()
        getObjectFromGUID(IDs.Cards.RingBearers).clearButtons()
        local Index = 0
        local List = {}
        local Order = { "Gandalf", "Strider", "Boromir", "Legolas", "Gimli", "Meriadoc", "Peregrin", "Smeagol", "Gollum" }
        local Rotation = { 80, 0, 0 }
        if CompactMode then
            -- getObjectFromGUID(FellowshipRedZoneID).setPosition({-36.35,1.6,-25.5})
            -- getObjectFromGUID(FellowshipYellowZoneID).setPosition({-36.35,1.6,-25.5})
            Rotation = { 80, 180, 0 }
        else
            -- getObjectFromGUID(FellowshipRedZoneID).setPosition({36.35,1.6,26.5})
            -- getObjectFromGUID(FellowshipYellowZoneID).setPosition({36.35,1.6,26.5})
        end

        DetectGuide()
        for O, Obj in pairs(
            Physics.cast(
                {
                    origin = { 32.9, 1, 20.0 },
                    direction = { 0, 1, 0 },
                    type = 3,
                    size = { 5, 1, 9.5 },
                    orientation = { 0, 0, 0 },
                    max_distance = 0,
                    debug = false
                }
            )
        ) do
            if Obj.hit_object.type == "Card" and Obj.hit_object.getGUID() ~= IDs.Cards.RingBearers then
                Index = Index + 1
                Obj.hit_object.setHiddenFrom({ "Red", "Yellow" })
                Obj.hit_object.setPositionSmooth(Spots.CompanionCards.Searched[Index], false, true)
                Obj.hit_object.setRotationSmooth(Rotation, false, true)
                Obj.hit_object.setLock(true)
                table.insert(List, Obj.hit_object.getGUID())
                FellowshipCardMenu(Obj.hit_object)
                coroutine.yield(0)
            elseif Obj.hit_object.type == "Deck" then
                for I, Item in pairs(Obj.hit_object.getObjects()) do
                    Index = Index + 1
                    local CardObj =
                        Obj.hit_object.takeObject(
                            { smooth = true, position = Spots.CompanionCards.Searched[Index], rotation = Rotation }
                        )
                    CardObj.setHiddenFrom({ "Red", "Yellow" })
                    CardObj.setLock(true)
                    CardObj.setPositionSmooth(Spots.CompanionCards.Searched[Index], false, true)
                    CardObj.setRotationSmooth(Rotation, false, true)
                    table.insert(List, CardObj.getGUID())
                    FellowshipCardMenu(CardObj)
                end
                coroutine.yield(0)
            end
        end

        Index = 0

        local ButtonPosition = { 0, 0, -2.5 }
        if CompactMode then
            ButtonPosition = { -37.5, 0, 16.7 }
        end

        getObjectFromGUID(IDs.Cards.RingBearers).createButton(
            {
                click_function = "BuildFellowshipDeck",
                function_owner = Global,
                label = --[[ui:fellowship.done]]"Done",
                position = ButtonPosition,
                rotation = { 0, 0, 0 },
                scale = { 0.5, 0.5, 0.5 },
                color = { 0.8, 0.8, 1 },
                font_color = { 0, 0, 0 },
                width = 1800,
                height = 400,
                font_size = 200,
                tooltip = --[[ui:fellowship.build]]"Build the Fellowship Deck."
            }
        )
        return 1
    end

    if PlayerColor == "Red" then
        printToAll(--[[ui:fellowship.sauron]]"Sauron cannot search the Fellowship.", { 1, 1, 0 })
    elseif PlayerColor == "Yellow" then
        printToAll(--[[ui:fellowship.saruman]]"Saruman cannot search the Fellowship.", { 1, 1, 0 })
    else
        startLuaCoroutine(Global, "SearchFellowshipCoroutine")
    end
end

function FellowshipCardMenu(CardObj)
    -- buttons
    CardObj.clearButtons()
    -- guide?
    if Guide == CardObj.getGUID() then
        CardObj.createButton(
            {
                click_function = "SearchFellowship",
                function_owner = Global,
                label = --[[ui:fellowship.guide]]"Fellowship Guide",
                position = { 0, 0.2, -1.42 },
                scale = { 0.5, 0.5, 0.5 },
                font_color = { 1, 1, 0 },
                width = 0,
                height = 0,
                font_size = 200
            }
        )
    elseif tonumber(ReadTag({ Text = CardObj.getDescription(), Var = "Level", Default = "0" })) >= GuideLevel then
        CardObj.createButton(
            {
                click_function = "GuideTheFellowship",
                function_owner = Global,
                label = --[[ui:fellowship.become]]"Become the Guide",
                position = { 0, 0.2, -1.42 },
                scale = { 0.5, 0.5, 0.5 },
                color = { 1, 1, 1, 0.9 },
                font_color = { 0, 0, 0 },
                width = 1800,
                height = 250,
                font_size = 200,
                tooltip = --[[text:fellowship.heroCardGuide]]"Set " .. CardObj.getName() .. " as the New Fellowship Guide."--[[/text]]
            }
        )
    else
        CardObj.createButton(
            {
                click_function = "GuideTheFellowship",
                function_owner = Global,
                label = --[[ui:fellowship.become]]"Become the Guide",
                position = { 0, 0.2, -1.42 },
                scale = { 0.5, 0.5, 0.5 },
                color = { 1, 1, 1, 0.6 },
                font_color = { 0, 0, 0 },
                width = 1800,
                height = 250,
                font_size = 200,
                tooltip = --[[text:fellowship.heroCardLow]]"Set " .. CardObj.getName() .. " as the New Fellowship Guide.\n(Level is too low)."--[[/text]]
            }
        )
    end

    if CardObj.getGUID() ~= IDsBase.Cards.Gollum then
        CardObj.createButton(
            {
                click_function = "SeparateCardFromFellowship",
                function_owner = Global,
                label = --[[ui:fellowship.separate]]"Separate",
                position = { -0.2, 0.2, 1.1 },
                scale = { 0.5, 0.5, 0.5 },
                color = { 1, 1, 1, 0.9 },
                font_color = { 0, 0, 0 },
                width = 1100,
                height = 250,
                font_size = 200,
                tooltip = --[[text:fellowship.heroCardLeave]]"Seperate " .. CardObj.getName() .. " from the Fellowship."--[[/text]]
            }
        )
        CardObj.createButton(
            {
                click_function = "ConfirmCompanionDeath",
                function_owner = Global,
                label = --[[ui:fellowship.dead]]"Dead",
                position = { -0.2, 0.2, 1.4 },
                scale = { 0.5, 0.5, 0.5 },
                color = { 1, 1, 1, 0.9 },
                font_color = { 0, 0, 0 },
                width = 1100,
                height = 250,
                font_size = 200,
                tooltip = --[[text:fellowship.kill]]"Kill " .. CardObj.getName() .. "."--[[/text]]
            }
        )
    end
end

function ConfirmCompanionDeath(CardObj)
    -- buttons
    CardObj.clearButtons()
    CardObj.createButton(
        {
            click_function = "ConfirmCompanionDeath",
            function_owner = Global,
            label = --[[ui:fellowship.confirm]]"Dead?",
            position = { 0, 0.2, 1.4 },
            scale = { 0.5, 0.5, 0.5 },
            font_color = { 1, 1, 0 },
            width = 0,
            height = 0,
            font_size = 200
        }
    )
    CardObj.createButton(
        {
            click_function = "KillCompanionCard",
            function_owner = Global,
            label = --[[ui:fellowship.yes]]"Yes",
            position = { 0.7, 0.2, 1.4 },
            scale = { 0.5, 0.5, 0.5 },
            color = { 1, 1, 1, 0.9 },
            font_color = { 0, 0, 0 },
            width = 500,
            height = 250,
            font_size = 200,
            tooltip = --[[text:fellowship.confirmYes]]"YES: " .. CardObj.getName() .. " is dead."--[[/text]]
        }
    )
    CardObj.createButton(
        {
            click_function = "FellowshipCardMenu",
            function_owner = Global,
            label = --[[ui:fellowship.no]]"No",
            position = { -0.7, 0.2, 1.4 },
            scale = { 0.5, 0.5, 0.5 },
            color = { 1, 1, 1, 0.9 },
            font_color = { 0, 0, 0 },
            width = 500,
            height = 250,
            font_size = 200,
            tooltip = --[[text:fellowship.confirmNo]]"NO: " .. CardObj.getName() .. " is not dead."--[[/text]]
        }
    )
end

function KillCompanionCard(CardObj)
    -- Kill this Companion, and remove from the game
    printToAll(--[[text:fellowship.died]]CardObj.getName() .. " has died."--[[/text]], { 1, 1, 0 })
    -- guide died?
    if Guide == CardObj.getGUID() then
        Guide = ""
        GuideLevel = 0
    end

    -- remove token from bag
    for I, Item in pairs(getObjectFromGUID("043c9c").getObjects()) do
        if IDsBase.CompanionTokens[IDsBase.CardCompanions[CardObj.getGUID()]] == Item.guid then
            getObjectFromGUID("416864").putObject(
                getObjectFromGUID("043c9c").takeObject(
                    { guid = Item.guid, smooth = true, position = getObjectFromGUID("416864").getPosition() }
                )
            )
            break
        end
    end

    -- remove any buttons from card
    CardObj.clearButtons()
    CardObj.setHiddenFrom()
    CardObj.setLock(false)
    CardObj.setDescription(string.gsub(CardObj.getDescription(), "Fellowship;", ""))
    -- CardObj.setDescription(string.gsub(CardObj.getDescription(),"Dead;","").."Dead;")
    -- try to locate the figure and remove it
    for O, Obj in pairs(getAllObjects()) do
        -- if Obj.getName() == "Boromir" then print(Obj.getName(),":",Obj.getGUID(),":",Obj.type) end
        if figureRole(Obj) == "GandalfTheGrey" then
            PlaySound({ ID = 6 })
            -- sorrow
        end

        if
            (Obj.type == "Figurine" or Obj.type == "Tileset") and IDsBase.CardCompanions[CardObj.getGUID()] == figureRole(Obj) and
            string.find(Obj.getDescription(), "Companion;") ~= nil
        then
            getObjectFromGUID("416864").putObject(Obj)
            break
        end
    end

    -- remove the card from the game
    getObjectFromGUID("416864").putObject(CardObj)
    -- refresh fellowship menu?
    if not SearchingFellowship then
        FellowshipMenu()
    end
end

function GuideTheFellowship(CardObj)
    Guide = CardObj.getGUID()
    GuideLevel = tonumber(ReadTag({ Text = CardObj.getDescription(), Var = "Level", Default = 0 }))
    -- broadcastToAll(Guide.." (Level:"..GuideLevel..") is now the Fellowship Guide.", {1,1,0})

    for O, Obj in pairs(getAllObjects()) do
        if Obj.type == "Card" and string.find(Obj.getDescription(), "Fellowship;") ~= nil then
            -- buttons
            Obj.clearButtons()
            -- guide?
            if Guide == Obj.getGUID() then
                Obj.createButton(
                    {
                        click_function = "SearchFellowship",
                        function_owner = Global,
                        label = --[[ui:fellowship.guide]]"Fellowship Guide",
                        position = { 0, 0.2, -1.42 },
                        scale = { 0.5, 0.5, 0.5 },
                        font_color = { 1, 1, 0 },
                        width = 0,
                        height = 0,
                        font_size = 200
                    }
                )
            elseif tonumber(ReadTag({ Text = Obj.getDescription(), Var = "Level", Default = "0" })) >= GuideLevel then
                Obj.createButton(
                    {
                        click_function = "GuideTheFellowship",
                        function_owner = Global,
                        label = --[[ui:fellowship.become]]"Become the Guide",
                        position = { 0, 0.2, -1.42 },
                        scale = { 0.5, 0.5, 0.5 },
                        color = { 1, 1, 1, 0.9 },
                        font_color = { 0, 0, 0 },
                        width = 1800,
                        height = 250,
                        font_size = 200,
                        tooltip = --[[text:fellowship.chosenCardGuide]]"Set " .. Obj.getName() .. " as the New Fellowship Guide."--[[/text]]
                    }
                )
            else
                Obj.createButton(
                    {
                        click_function = "GuideTheFellowship",
                        function_owner = Global,
                        label = --[[ui:fellowship.become]]"Become the Guide",
                        position = { 0, 0.2, -1.42 },
                        scale = { 0.5, 0.5, 0.5 },
                        color = { 1, 1, 1, 0.6 },
                        font_color = { 0, 0, 0 },
                        width = 1800,
                        height = 250,
                        font_size = 200,
                        tooltip = --[[text:fellowship.chosenCardLow]]"Set " .. Obj.getName() .. " as the New Fellowship Guide.\n(Level is too low)."--[[/text]]
                    }
                )
            end

            Obj.createButton(
                {
                    click_function = "SeparateCardFromFellowship",
                    function_owner = Global,
                    label = --[[ui:fellowship.separate]]"Separate",
                    position = { -0.2, 0.2, 1.2 },
                    scale = { 0.5, 0.5, 0.5 },
                    color = { 1, 1, 1, 0.9 },
                    font_color = { 0, 0, 0 },
                    width = 1100,
                    height = 250,
                    font_size = 200,
                    tooltip = --[[text:fellowship.chosenCardLeave]]"Seperate " .. Obj.getName() .. " from the Fellowship."--[[/text]]
                }
            )
        end
    end
end

function SeparateCompanionFromFellowship(CompanionName, CompanionObj)
    if not CompanionName then return end
    local guid = GetIDs().Companions[CompanionName]
    local figure = CompanionObj or (guid and getObjectFromGUID(guid))
    local companionCaption = figure and figure.getName() or CompanionName
    -- describe action to players
    printToAll(--[[text:fellowship.leave]]companionCaption .. " separated from the Fellowship."--[[/text]], { 0.4, 0.4, 1 })
    if IDsBase.CardCompanions[Guide] == CompanionName then
        printToAll(--[[text:fellowship.former]]companionCaption .. " is no longer the Fellowship Guide."--[[/text]], { 1, 1, 0 })
        Guide = ""
        GuideLevel = 0
    end

    -- remove token from bag
    for I, Item in pairs(getObjectFromGUID("043c9c").getObjects()) do
        if IDsBase.CompanionTokens[CompanionName] == Item.guid then
            getObjectFromGUID("416864").putObject(
                getObjectFromGUID("043c9c").takeObject(
                    { guid = Item.guid, smooth = true, position = getObjectFromGUID("416864").getPosition() }
                )
            )
            break
        end
    end

    -- locate the card. If it's in the fellowship box or line up, then separate it
    local CardObj = nil
    -- in the fellowship lineup?
    for O, Obj in pairs(getAllObjects()) do
        if
            Obj.type == "Card" and IDsBase.CardCompanions[Obj.getGUID()] == CompanionName and
            string.find(Obj.getDescription(), "Fellowship;") ~= nil
        then
            CardObj = Obj
            break
        end
    end

    -- if not found, then look in the fellowship card stack
    if CardObj == nil then
        for O, Obj in pairs(
            Physics.cast(
                {
                    origin = { 32.9, 1, 20.0 },
                    direction = { 0, 1, 0 },
                    type = 3,
                    size = { 5, 1, 9.5 },
                    orientation = { 0, 0, 0 },
                    max_distance = 0,
                    debug = false
                }
            )
        ) do
            if
                Obj.hit_object.type == "Card" and IDsBase.CardCompanions[Obj.hit_object.getGUID()] == CompanionName and
                string.find(Obj.hit_object.getDescription(), "Companion;") ~= nil
            then
                CardObj = Obj.hit_object
                break
            elseif Obj.hit_object.type == "Deck" then
                for I, Item in pairs(Obj.hit_object.getObjects()) do
                    if IDsBase.CardCompanions[Item.guid] == CompanionName then
                        CardObj = Obj.hit_object.takeObject({ guid = Item.guid })
                        break
                    end
                end
            end
        end
    end

    if CardObj ~= nil then
        -- get first open companion card spot
        local Open = true -- assume true until proven false.
        local OpenSpot = Spots.CompanionCards.Separated[1]
        for S = 1, #Spots.CompanionCards.Separated do
            Open = true -- assume true until proven false.
            for O, Obj in pairs(
                Physics.cast(
                    {
                        origin = Spots.CompanionCards.Separated[S],
                        direction = { 0, 1, 0 },
                        type = 3,
                        size = { 1, 1, 1 },
                        orientation = { 0, 0, 0 },
                        max_distance = 0,
                        debug = false
                    }
                )
            ) do
                if Obj.hit_object.type == "Card" or Obj.hit_object.type == "Deck" then
                    Open = false
                    break
                end
            end

            if Open then
                OpenSpot = Spots.CompanionCards.Separated[S]
                break
            end
        end

        -- remove any buttons from card
        CardObj.clearButtons()
        CardObj.setHiddenFrom()
        -- move card from fellowship deck (or lineup) to the table face up
        CardObj.setLock(false)
        if CompactMode then
            CardObj.setRotationSmooth({ 0, 180, 0 }, false, false)
        else
            CardObj.setRotationSmooth({ 0, 0, 0 }, false, false)
        end

        -- CardObj.setPositionSmooth(OpenSpot,false,false)
        CardObj.setPosition(OpenSpot)
        -- remove fellowship; tag and add Separated; tag to the card
        CardObj.setDescription(string.gsub(CardObj.getDescription(), "Fellowship;", ""))
        CardObj.setDescription(string.gsub(CardObj.getDescription(), "Separated;", "") .. "Separated;")
    end

    if not SearchingFellowship then
        FellowshipMenu()
    end

    return CardObj
end

function ReturnCompanionToFellowship(CompanionObj)
    -- CompantionObj is a figure dropped into the fellowhip box
    printToAll(--[[text:fellowship.join]]CompanionObj.getName() .. " has joined the Fellowship."--[[/text]], { 1, 1, 0 })
    -- does Gollum flee?
    if Guide == IDsBase.Cards.Gollum then
        printToAll(--[[ui:fellowship.flee]]"Gollum flees the Fellowship!")
        MoveObject(
            { ID = GetIDs().Companions.Gollum, Type = "Figurine", Position = { 39.5, 1.1, 20.0 }, Rotation = { 0, 0, 0 }, smooth = true }
        )
        MoveObject(
            {
                ID = IDsBase.Cards.Gollum,
                Type = "Card",
                Position = { 39.5, 0.97, 20.0 },
                Rotation = { 0, 180, 180 },
                smooth = true
            }
        )
        Guide = ""
        GuideLevel = 0
    end

    -- return token to fellowship bag(416864 to 043c9c)
    for I, Item in pairs(getObjectFromGUID("416864").getObjects()) do
        if
            IDsBase.CompanionTokens[figureRole(CompanionObj)] == Item.guid and
            string.find(Item.description, "Counter;Companion;") ~= nil
        then
            getObjectFromGUID("043c9c").putObject(
                getObjectFromGUID("416864").takeObject(
                    { guid = Item.guid, smooth = true, position = getObjectFromGUID("043c9c").getPosition() }
                )
            )
            break
        end
    end

    -- check for the token on the table if not in the bag
    for O, Obj in pairs(getAllObjects()) do
        if
            IDsBase.CompanionTokens[figureRole(CompanionObj)] == Obj.getGUID() and
            string.find(Obj.getDescription(), "Counter;Companion;") ~= nil
        then
            getObjectFromGUID("043c9c").putObject(Obj)
            break
        end
    end

    -- look for a matching card tagged with seperated; on the table or smeagol card if its him
    local CardObj = nil
    for O, Obj in pairs(getAllObjects()) do
        if
            Obj.type == "Card" and IDsBase.CardCompanions[Obj.getGUID()] == figureRole(CompanionObj) and
            string.find(Obj.getDescription(), "Separated;") ~= nil
        then
            CardObj = Obj
            break
        elseif Obj.type == "Card" and figureRole(CompanionObj) == "Smeagol" and Obj.getGUID() == IDsBase.Cards.Smeagol then
            Guide = IDsBase.Cards.Smeagol
            printToAll(--[[ui:fellowship.smeagol]]"Smeagol is now the Fellowship guide.", { 1, 1, 0 })
            CardObj = Obj
            break
        elseif
            Obj.type == "Card" and figureRole(CompanionObj) == "Gollum" and Obj.getGUID() == IDsBase.Cards.Gollum
        then
            CardObj = Obj
            break
        end
    end

    if CardObj ~= nil then
        -- remove separated; tag and add fellowship; tag to the card
        CardObj.setDescription(string.gsub(CardObj.getDescription(), "Separated;", ""))
        CardObj.setDescription(string.gsub(CardObj.getDescription(), "Fellowship;", "") .. "Fellowship;")
        if CardObj.getGUID() == IDsBase.Cards.Smeagol then
            BuildFellowshipDeck()
        else
            -- lift up fellowship cards
            for O, Obj in pairs(
                Physics.cast(
                    {
                        origin = { 32.9, 1, 20.0 },
                        direction = { 0, 1, 0 },
                        type = 3,
                        size = { 5, 1, 9.5 },
                        orientation = { 0, 0, 0 },
                        max_distance = 0,
                        debug = false
                    }
                )
            ) do
                if Obj.hit_object.type == "Card" and Obj.hit_object.getGUID() ~= IDsBase.Cards.RingBearers then
                    Obj.hit_object.setPositionSmooth(
                        {
                            Obj.hit_object.getPosition().x,
                            Obj.hit_object.getPosition().y + 1,
                            Obj.hit_object.getPosition().z
                        },
                        false,
                        false
                    )
                end
            end

            -- place the card back into the fellowship
            CardObj.setPosition({ 32.9, 1.01, 20.0 })
            CardObj.setRotation({ 0, 180, 180 })
            printToAll(--[[text:fellowship.stack]]CompanionObj.getName() .. "'s Card was placed into the Fellowship card stack."--[[/text]])
        end
    end

    if not SearchingFellowship then
        FellowshipMenu()
    end
end

function SeparateCardFromFellowship(CardObj)
    local IDs = GetIDs()
    local id = IDs.Companions.TheRingBearers
    local RBObj = id and getObjectFromGUID(id)
    if not RBObj then printToAll(--[[ui:fellowship.missingFigure]]"Missing Companions.TheRingBearers") return end
    local SeparateRegion = ReadTag({ Text = RBObj.getGMNotes(), Var = "Region", Default = "(Unknown Region)" })
    local FellowshipTrack = math.floor((getObjectFromGUID("6b62ef").getPosition().x - 5.0) / 1.58)
    -- remove buttons from card
    CardObj.clearButtons()
    CardObj.setHiddenFrom()
    -- describe action to players
    printToAll(
        --[[text:fellowship.depart]]CardObj.getName() ..
        " separated from the Fellowship at " ..
        mapCaption(SeparateRegion) .. ".\n(Fellowship Track was at: " .. FellowshipTrack .. ")."--[[/text]],
        { 0.4, 0.4, 1 }
    )
    if Guide == CardObj.getGUID() then
        printToAll(--[[text:fellowship.formerCard]]CardObj.getName() .. " is no longer the Fellowship Guide."--[[/text]], { 1, 1, 0 })
        Guide = ""
        GuideLevel = 0
    end

    -- remove token from bag
    for I, Item in pairs(getObjectFromGUID("043c9c").getObjects()) do
        if IDsBase.CompanionTokens[IDsBase.CardCompanions[CardObj.getGUID()]] == Item.guid then
            getObjectFromGUID("416864").putObject(
                getObjectFromGUID("043c9c").takeObject(
                    { guid = Item.guid, smooth = true, position = getObjectFromGUID("416864").getPosition() }
                )
            )
            break
        end
    end

    -- get first open companion card spot
    local Open = true -- assume true until proven false.
    local OpenSpot = Spots.CompanionCards.Separated[1]
    for S = 1, #Spots.CompanionCards.Separated do
        Open = true -- assume true until proven false.
        for O, Obj in pairs(
            Physics.cast(
                {
                    origin = Spots.CompanionCards.Separated[S],
                    direction = { 0, 1, 0 },
                    type = 3,
                    size = { 1, 1, 1 },
                    orientation = { 0, 0, 0 },
                    max_distance = 0,
                    debug = false
                }
            )
        ) do
            if Obj.hit_object.type == "Card" or Obj.hit_object.type == "Deck" then
                Open = false
                break
            end
        end

        if Open then
            OpenSpot = Spots.CompanionCards.Separated[S]
            break
        end
    end

    -- move card from fellowship deck (or lineup) to the table face up
    CardObj.setLock(false)
    if CompactMode then
        CardObj.setRotationSmooth({ 0, 180, 0 }, false, false)
    else
        CardObj.setRotationSmooth({ 0, 0, 0 }, false, false)
    end

    CardObj.setPositionSmooth(OpenSpot, false, false)
    -- remove fellowship; tag and add Separated; tag to the card
    CardObj.setDescription(string.gsub(CardObj.getDescription(), "Fellowship;", ""))
    CardObj.setDescription(string.gsub(CardObj.getDescription(), "Separated;", "") .. "Separated;")
    -- move and ping matching figurine if it is in the fellowship box
    local FigureObj = nil
    for O, Obj in pairs(
        Physics.cast(
            {
                origin = { 27.6, 1, 20.0 },
                direction = { 0, 1, 0 },
                type = 3,
                size = { 3, 1, 9.5 },
                orientation = { 0, 0, 0 },
                max_distance = 0,
                debug = false
            }
        )
    ) do
        if
            IDsBase.CardCompanions[CardObj.getGUID()] == figureRole(Obj.hit_object) and
            (Obj.hit_object.type == "Figurine" or Obj.hit_object.type == "Tileset") and
            string.find(Obj.hit_object.getDescription(), "Character;") ~= nil
        then
            Obj.hit_object.setPositionSmooth({ OpenSpot[1], 1.1, OpenSpot[3] - 5 }, false, false)
            Obj.hit_object.setRotationSmooth({ 0, 0, 0 }, false, false)
            if Player["Blue"].seated then
                Player["Blue"].pingTable({ OpenSpot[1], 1.1, OpenSpot[3] - 5 })
            end

            printToAll(--[[text:fellowship.place]]"Place " .. CardObj.getName() .. " Figurine on the game board."--[[/text]], { 0.4, 0.4, 1 })
            break
        end
    end
end

function BuildFellowshipDeck()
    if not ringCard() then return end
    local IDs = GetIDs()
    getObjectFromGUID(IDs.Cards.RingBearers).clearButtons()
    local Index = 0
    for O, Obj in pairs(getAllObjects()) do
        if Obj.type == "Card" and string.find(Obj.getDescription(), "Fellowship;") ~= nil then
            Index = Index + 1
            Obj.clearButtons()
            Obj.setHiddenFrom()
            if Obj.getGUID() == Guide then
                Obj.setPositionSmooth({ 32.9, 5, 20.0 }, false, true)
                Obj.setRotation({ 0, 180, 0 })
                Obj.setLock(false)
            else
                Obj.setPositionSmooth({ 32.9, 1 + Index * 0.2, 20.0 }, false, true)
                Obj.setRotation({ 0, 180, 180 })
                Obj.setLock(false)
            end
        end
    end

    -- getObjectFromGUID(FellowshipRedZoneID).setPosition({36.5,-2,26.5})
    -- getObjectFromGUID(FellowshipYellowZoneID).setPosition({36.5,-2,26.5})
    Wait.time(FellowshipMenu, 2)
end

-- {DiceID=""}
function InsertActionRoll(Params)
    -- only insert this dice roll if it did not already roll in this batch
    local Dupe = false
    local Side = getObjectFromGUID(Params.DiceID).getVar("Side")
    for R = 1, #Dice.Action[Side].RollingTable do
        if Dice.Action[Side].RolledTable[R] == Params.DiceID then
            Dupe = true
            break
        end
    end

    if not Dupe then
        table.insert(Dice.Action[Side].RollingTable, Params.DiceID)
        table.insert(Dice.Action[Side].RolledTable, Params.DiceID)
        if not Dice.Action[Side].Rolling then
            RollActionDice(Side)
        end
    end
end

-- {DiceID=""}
function DeleteActionRoll(Params)
    -- remove this dice from roll tables
    local Side = getObjectFromGUID(Params.DiceID).getVar("Side")
    for R = 1, #Dice.Action[Side].RollingTable do
        if Dice.Action[Side].RollingTable[R] == Params.DiceID then
            table.remove(Dice.Action[Side].RollingTable, R)
            break
        end
    end

    for R = 1, #Dice.Action[Side].RolledTable do
        if Dice.Action[Side].RolledTable[R] == Params.DiceID then
            table.remove(Dice.Action[Side].RolledTable, R)
            break
        end
    end
end

-- {DiceID=""}
function ReportActionRoll(Params)
    -- remove this dice from rolling table and report result
    local Side = getObjectFromGUID(Params.DiceID).getVar("Side")
    for R = 1, #Dice.Action[Side].RollingTable do
        if Dice.Action[Side].RollingTable[R] == Params.DiceID then
            table.remove(Dice.Action[Side].RollingTable, R)
            table.insert(Dice.Action[Side].ResultTable, getObjectFromGUID(Params.DiceID).getRotationValue())
            break
        end
    end
end

function RollActionDice(Side)
    function RollingActionDiceCoroutine()
        -- start this coroutine when any of this player's action dice start rolling
        -- signal this player is rolling a batch of their dice
        Dice.Action[Side].Rolling = true
        -- clear results table, we're collecting a new results table now
        Dice.Action[Side].ResultTable = {}
        -- keep looping until all rolling dice come to rest
        while #Dice.Action[Side].RollingTable > 0 do
            coroutine.yield(0)
        end
        -- while
        local SideName = "Shadow"
        if Side == "Shadow" then
            DiceColor = { 1, 0.4, 0.4 }
        else -- assume FPP
            DiceColor = { 0.4, 0.4, 1 }
            SideName = "Free Peoples"
        end

        -- display this batch of dice roll results
        printToAll("-- -- -- ", DiceColor)
        if #Dice.Action[Side].RolledTable == 1 then
            Dice.Action[Side].ResultText =
                --[[text:misc.one]]mapCaption(SideName) .. " Player rolled an Action Die: [" .. diceCaption(getObjectFromGUID(Dice.Action[Side].RolledTable[1]).getRotationValue()) .. "]"--[[/text]]
            UpdateDiceStats({ Result = Dice.Action[Side].ResultTable[1], Type = "Action", Side = Side })
        else
            Dice.Action[Side].ResultText =
                --[[text:misc.batch]]mapCaption(SideName) .. " Player rolled " .. #Dice.Action[Side].RolledTable .. " Action Dice:\n"--[[/text]]
            for R = 1, #Dice.Action[Side].ResultTable do
                Dice.Action[Side].ResultText =
                    Dice.Action[Side].ResultText .. "[" .. diceCaption(Dice.Action[Side].ResultTable[R]) .. "]  "
                UpdateDiceStats({ Result = Dice.Action[Side].ResultTable[R], Type = "Action", Side = Side })
            end
        end

        broadcastToAll(Dice.Action[Side].ResultText, DiceColor)
        printToAll("\n")
        -- clear Tables
        Dice.Action[Side].RollingTable = {}
        Dice.Action[Side].RolledTable = {}
        -- signal this player is done rolling this batch of dice
        Dice.Action[Side].Rolling = false
        return 1
    end

    startLuaCoroutine(Global, "RollingActionDiceCoroutine")
end

-- {Result=1|2|3|4|5|6|FaceName",Type="Action|Combat|Faction|Special",Side="FreePeoples|Shadow"}
function UpdateDiceStats(Params)
    if Params.Type == "Action" then
        Dice.Stats[Params.Type][Params.Side].RollCount = Dice.Stats[Params.Type][Params.Side].RollCount + 1
        if Dice.Stats[Params.Type][Params.Side].Results[Params.Result] == nil then
            Dice.Stats[Params.Type][Params.Side].Results[Params.Result] = 1
        else
            Dice.Stats[Params.Type][Params.Side].Results[Params.Result] =
                Dice.Stats[Params.Type][Params.Side].Results[Params.Result] + 1
        end
    elseif Params.Type == "Combat" then
        Dice.Stats[Params.Type][Params.Side].RollCount = Dice.Stats[Params.Type][Params.Side].RollCount + 1
        Dice.Stats[Params.Type][Params.Side].Results[tonumber(Params.Result)] =
            Dice.Stats[Params.Type][Params.Side].Results[tonumber(Params.Result)] + 1
    elseif Params.Type == "Faction" then
    end
end

function DisplayDiceStats(Params)
    -- this function allows calls from other objects.
    ReportDiceStats(nil, Params and Params.PlayerColor)
end

function ReportDiceStats(PanelObj, PlayerColor)
    if not PlayerColor or PlayerColor == "" or PlayerColor == "Grey" or not Player[PlayerColor] then return end
    if not Player[PlayerColor].seated then
        -- this player color is not seated.
        printToAll(--[[text:misc.seat]]mapCaption(PlayerColor) .. " Player is not seated."--[[/text]])
    else -- print to player color only
        printToColor("-- -- -- ", PlayerColor, { 0.4, 0.4, 1 })
        printToColor(--[[ui:stats.combatFP]]"Free Peoples Combat Dice Stats:", PlayerColor, { 0.4, 0.4, 1 })
        if Dice.Stats.Combat.FreePeoples.RollCount > 0 then
            for I = 1, 6 do
                printToColor(
                    " " ..
                    I ..
                    ": " ..
                    string.format(
                        "%.1f",
                        100 * Dice.Stats.Combat.FreePeoples.Results[I] /
                        Dice.Stats.Combat.FreePeoples.RollCount
                    ) ..
                    "% (" ..
                    Dice.Stats.Combat.FreePeoples.Results[I] ..
                    "/" .. Dice.Stats.Combat.FreePeoples.RollCount .. ")",
                    PlayerColor,
                    { 0.4, 0.4, 1 }
                )
            end
        else -- no combat rolls yet.
            printToColor(--[[ui:stats.noCombat]]"  (Zero Combat Rolls).", PlayerColor, { 0.4, 0.4, 1 })
        end

        printToColor("-- -- -- ", PlayerColor, { 1, 0.4, 0.4 })
        printToColor(--[[ui:stats.combatSA]]"Shadow Combat Dice Stats:", PlayerColor, { 1, 0.4, 0.4 })
        if Dice.Stats.Combat.Shadow.RollCount > 0 then
            for I = 1, 6 do
                printToColor(
                    " " ..
                    I ..
                    ": " ..
                    string.format(
                        "%.1f",
                        100 * Dice.Stats.Combat.Shadow.Results[I] / Dice.Stats.Combat.Shadow.RollCount
                    ) ..
                    "% (" ..
                    Dice.Stats.Combat.Shadow.Results[I] ..
                    "/" .. Dice.Stats.Combat.Shadow.RollCount .. ")",
                    PlayerColor,
                    { 1, 0.4, 0.4 }
                )
            end
        else -- no combat rolls yet.
            printToColor(--[[ui:stats.noCombat]]"  (Zero Combat Rolls).", PlayerColor, { 1, 0.4, 0.4 })
        end

        printToColor("-- -- -- ", PlayerColor, { 0.4, 0.4, 1 })
        printToColor(--[[ui:stats.actionFP]]"Free Peoples Action Dice Stats:", PlayerColor, { 0.4, 0.4, 1 })
        if Dice.Stats.Action.FreePeoples.RollCount > 0 then
            for Face, Count in pairs(Dice.Stats.Action.FreePeoples.Results) do
                printToColor(
                    " " ..
                    diceCaption(Face) ..
                    ": " ..
                    string.format("%.1f", 100 * Count / Dice.Stats.Action.FreePeoples.RollCount) ..
                    "% (" .. Count .. "/" .. Dice.Stats.Action.FreePeoples.RollCount .. ")",
                    PlayerColor,
                    { 0.4, 0.4, 1 }
                )
            end
        else -- no combat rolls yet.
            printToColor(--[[ui:stats.noAction]]"  (Zero Action Rolls).", PlayerColor, { 0.4, 0.4, 1 })
        end

        printToColor("-- -- -- ", PlayerColor, { 1, 0.4, 0.4 })
        printToColor(--[[ui:stats.actionSA]]"Shadow Action Dice Stats:", PlayerColor, { 1, 0.4, 0.4 })
        if Dice.Stats.Action.Shadow.RollCount > 0 then
            for Face, Count in pairs(Dice.Stats.Action.Shadow.Results) do
                printToColor(
                    " " ..
                    diceCaption(Face) ..
                    ": " ..
                    string.format("%.1f", 100 * Count / Dice.Stats.Action.Shadow.RollCount) ..
                    "% (" .. Count .. "/" .. Dice.Stats.Action.Shadow.RollCount .. ")",
                    PlayerColor,
                    { 1, 0.4, 0.4 }
                )
            end
        else -- no combat rolls yet.
            printToColor(--[[ui:stats.noAction]]"  (Zero Action Rolls).", PlayerColor, { 1, 0.4, 0.4 })
        end

        -- print blank line for spacing
        printToColor("\n", PlayerColor, { 1, 0.4, 0.4 })
    end
end

function DiscardCard(CardObj)
    local DiscardObj = nil
    if string.find(CardObj.getDescription(), "Shadow;") ~= nil then
        if string.find(CardObj.getDescription(), "Character;") ~= nil then
            DiscardObj = getObjectFromGUID("61c02b")
        elseif string.find(CardObj.getDescription(), "Strategy;") ~= nil then
            DiscardObj = getObjectFromGUID("61c02b")
        elseif string.find(CardObj.getDescription(), "Faction;") ~= nil then
            DiscardObj = getObjectFromGUID("bbab30")
        end
    elseif string.find(CardObj.getDescription(), "FreePeoples;") ~= nil then
        if string.find(CardObj.getDescription(), "Character;") ~= nil then
            DiscardObj = getObjectFromGUID("b18c8a")
        elseif string.find(CardObj.getDescription(), "Strategy;") ~= nil then
            DiscardObj = getObjectFromGUID("b18c8a")
        elseif string.find(CardObj.getDescription(), "Faction;") ~= nil then
            DiscardObj = getObjectFromGUID("2d4c4f")
        end
    end

    if DiscardObj ~= nil then
        -- face up or down?
        if CardObj.getPosition().z < -50 or CardObj.getPosition().z > 50 then
            CardObj.setRotation({ DiscardObj.getRotation().x, DiscardObj.getRotation().y, 180 })
        else -- facedown
            CardObj.setRotation({ DiscardObj.getRotation().x, DiscardObj.getRotation().y, 0 })
        end

        CardObj.setPosition({ CardObj.getPosition().x, 6, CardObj.getPosition().z })
        CardObj.setPositionSmooth({ DiscardObj.getPosition().x, 3, DiscardObj.getPosition().z }, false, false)
    else
        printToAll(--[[ui:hand.missing]]"Unable to find the Discard Pile for this card.", { 1, 1, 0 })
    end
end

-- ARMY FORMATION SCRIPT v7 ===
-- Gaps between units of the same type and units of different types
local UNIT_SPACING = 0.005
local TYPE_SPACING = 0.05
-- Which type the faction units are grouped with, can be regular, elite, character or leader
local FACTION_UNITS_WITH = "elite"
-- Forces each group to stick to a single row, regardless of the settings
local FORCE_SINGLE_ROW_ENABLED = false
-- Allows for merging leaders and characters with elites when the sum of those is below the set value
local MERGE_ELITE_AND_BACK_ROW_ENABLED = true
local MERGE_ELITE_AND_BACK_ROW_UNIT_COUNT = 4

local MESSAGE_COLOUR = Color.White

-- Elites behind regular settings
local MAX_REG_BEFORE_TWO_ROWS = 6
local MAX_ELITE_BEFORE_TWO_ROWS = 4
local MAX_BACK_BEFORE_TWO_ROWS = 4
local ELITES_BEHIND_REGULARS = true

-- Side by side settings
-- local MAX_REG_BEFORE_TWO_ROWS = 2
-- local MAX_ELITE_BEFORE_TWO_ROWS = 2
-- local MAX_BACK_BEFORE_TWO_ROWS = 5
-- local ELITES_BEHIND_REGULARS = false

PLAYER_SETTINGS = {
    Red = { target_friendly_units = true },
    Yellow = { target_friendly_units = true },
    Green = { target_friendly_units = true },
    Blue = { target_friendly_units = true }
}

local NP_KEY_TO_SPIN_INDEX = { [8] = 0, [9] = 3, [6] = 6, [3] = 9, [2] = 12, [1] = 15, [4] = 18, [7] = 21 }

local function getSide(desc)
    if (string.find(desc, "Shadow;") ~= nil) then
        return "sa"
    else
        return "fp"
    end
end

local function getType(desc)
    if (string.find(desc, "Regular;") ~= nil) then
        return "regular"
    end
    if (string.find(desc, "Elite;") ~= nil) then
        return "elite"
    end
    if (string.find(desc, "Faction;") ~= nil) then
        return FACTION_UNITS_WITH
    end
    if (string.find(desc, "Leader;") ~= nil) then
        return "leader"
    end
    return "character"
end

local function getNation(side, desc)
    if (side == "sa") then
        if (string.find(desc, "Sauron;") ~= nil) then
            return "sauron"
        end
        if (string.find(desc, "Isengard;") ~= nil) then
            return "isengard"
        end
        if (string.find(desc, "Haradrim;") ~= nil) then
            return "haradrim"
        end
        if (string.find(desc, "Spiders;") ~= nil) then
            return "spiders"
        end
        if (string.find(desc, "Dunlending;") ~= nil) then
            return "dunlending"
        end
        if (string.find(desc, "Corsairs;") ~= nil) then
            return "corsairs"
        end
    else
        if (string.find(desc, "North;") ~= nil) then
            return "north"
        end
        if (string.find(desc, "Dwarves;") ~= nil) then
            return "dwarves"
        end
        if (string.find(desc, "Gondor;") ~= nil) then
            return "gondor"
        end
        if (string.find(desc, "Elf;") ~= nil) then
            return "elf"
        end
        if (string.find(desc, "Rohan;") ~= nil) then
            return "rohan"
        end
        if (string.find(desc, "Ents;") ~= nil) then
            return "ents"
        end
        if (string.find(desc, "Eagles;") ~= nil) then
            return "eagles"
        end
        if (string.find(desc, "DeadMen;") ~= nil) then
            return "eagles"
        end
    end
    -- Characters and minions will return 'none'
    return "none"
end

-- Returns an object from the players hand to the board where it was originally picked up
local function returnToBoard(obj, player_color)
    obj.removeFromPlayerSelection(player_color)
    obj.setPosition(obj.pick_up_position)
    obj.setRotation(obj.pick_up_rotation)
    local zero_vector = vector(0, 0, 0)
    obj.setAngularVelocity(zero_vector)
    obj.setVelocity(zero_vector)
    obj.drop()
end

local function returnAllToBoard(player_color)
    local player = Player[player_color]
    local holding = player.getHoldingObjects()
    for _, obj in pairs(holding) do
        returnToBoard(obj, player_color)
    end
end

local function getRowCount(unit_count, max_row_units)
    if (FORCE_SINGLE_ROW_ENABLED) then
        return 1
    elseif (unit_count > max_row_units) then
        return 2
    elseif (unit_count > 0) then
        return 1
    else
        return 0
    end
end

local function compareNationGreater(a, b)
    return a["nation"] > b["nation"]
end

local function compareNationLess(a, b)
    return a["nation"] < b["nation"]
end

local function clamp(val, min, max)
    return math.min(math.max(val, min), max)
end

local function moveUnits(units, count, rows, cols, size, spacing, start_pos, rotation, spin_index)
    local col_spacing = vector(spacing, 0, 0):rotateOver("y", rotation)
    local row_spacing = vector(0, 0, spacing):rotateOver("y", rotation)
    local row_two_offset = vector((count % 2) * size / 2, 0, 0):rotateOver("y", rotation)

    local idx = 0
    for c = 1, cols do
        for r = 1, rows do
            idx = idx + 1
            if (idx <= count) then
                local unit = units[idx]
                unit["obj"].held_position_offset =
                    start_pos + col_spacing * (c - 1) - row_spacing * (r - 1) + row_two_offset * (r - 1)
                unit["obj"].held_spin_index = spin_index
            end
        end
    end
end

local function arrangeHeldUnits(np_key, player_color, holding)
    -- Determines who the player is and which side they are sorting based on key pressed
    local player_is_sa = player_color == "Red" or player_color == "Yellow"
    local sorting_friendly = PLAYER_SETTINGS[player_color]["target_friendly_units"]
    local sorting_sa = sorting_friendly and player_is_sa or not sorting_friendly and not player_is_sa

    local units = { regular = {}, elite = {}, leader = {}, character = {} }
    local max_unit_size = { regular = 0, elite = 0, leader = 0, character = 0 }

    -- Iterates on all held objects
    local unit_count = 0
    for _, obj in pairs(holding) do
        local desc = obj.getDescription()
        local side = getSide(desc)
        local sorting_side = sorting_sa and side == "sa" or not sorting_sa and side == "fp"

        -- Return any units from the wrong side or the fellowship back to the board
        if (not sorting_side or isRingFigure(obj)) then
            returnToBoard(obj, player_color)
        else
            -- Store the unit in a table along with its nation
            local unit = { obj = obj, nation = getNation(side, desc) }
            local type = getType(desc)
            table.insert(units[type], unit)
            -- Determine the size of the unit's base, write the maximum size to a table
            local bounds = obj.getBoundsNormalized()
            local max_bounds = math.max(bounds.size.x, bounds.size.z)
            max_unit_size[type] = math.max(max_unit_size[type], max_bounds)
            unit_count = unit_count + 1
        end
    end

    if (unit_count == 0) then
        if (sorting_friendly) then
            Player[player_color].broadcast(
                --[[ui:army.noFriendly]]"Not holding any friendly units. Press numpad 0 to toggle to enemies",
                MESSAGE_COLOUR
            )
        else
            Player[player_color].broadcast(
                --[[ui:army.noEnemy]]"Not holding any enemy units. Press numpad 0 to toggle to friendlies",
                MESSAGE_COLOUR
            )
        end
        return
    end

    local regular_size = max_unit_size["regular"]
    local elite_size = max_unit_size["elite"]
    local back_size = math.max(max_unit_size["leader"], max_unit_size["character"])

    local regular_count = #units["regular"]
    local elite_count = #units["elite"]
    local back_count = #units["leader"] + #units["character"]

    -- Sort the lists to ensure nations are grouped together
    if (ELITES_BEHIND_REGULARS) then
        table.sort(units["regular"], compareNationGreater)
    else
        table.sort(units["regular"], compareNationLess)
    end
    table.sort(units["elite"], compareNationGreater)
    table.sort(units["leader"], compareNationGreater)

    -- Inject characters in the middle of leaders
    local leader_center_idx = math.ceil(#units["leader"] / 2) + 1
    for i, char in ipairs(units["character"]) do
        table.insert(units["leader"], leader_center_idx + i - 1, char)
    end

    -- Inject characters + leaders into the middle of the elites and swap elites with back if enabled
    if (MERGE_ELITE_AND_BACK_ROW_ENABLED and elite_count + back_count <= MERGE_ELITE_AND_BACK_ROW_UNIT_COUNT) then
        local elite_center_idx = math.ceil(#units["elite"] / 2) + 1
        for i, char in ipairs(units["leader"]) do
            table.insert(units["elite"], elite_center_idx + i - 1, char)
        end
        back_count = back_count + elite_count
        elite_count = 0
        back_size = math.max(elite_size, back_size)
        units["leader"] = units["elite"]
    end

    local regular_rows = getRowCount(regular_count, MAX_REG_BEFORE_TWO_ROWS)
    local elite_rows = getRowCount(elite_count, MAX_ELITE_BEFORE_TWO_ROWS)
    local back_rows = getRowCount(back_count, MAX_BACK_BEFORE_TWO_ROWS)

    local regular_columns = math.ceil(regular_count / regular_rows)
    if (regular_count == 0) then
        regular_columns = 0
    end
    local elite_columns = math.ceil(elite_count / elite_rows)
    if (elite_count == 0) then
        elite_columns = 0
    end
    local back_columns = math.ceil(back_count / back_rows)
    if (back_count == 0) then
        back_columns = 0
    end

    -- Calculate the formation width of each group
    local regular_width = math.max(regular_columns - 1, 0) * (UNIT_SPACING + regular_size)
    local elite_width = math.max(elite_columns - 1, 0) * (UNIT_SPACING + elite_size)
    local back_width = math.max(back_columns - 1, 0) * (UNIT_SPACING + back_size)

    local regular_depth =
        math.max(0, (regular_rows - 0.5) * regular_size + math.floor(regular_rows - 0.5) * UNIT_SPACING)
    local elite_depth = math.max(0, (elite_rows - 0.5) * elite_size + math.floor(elite_rows - 0.5) * UNIT_SPACING)

    local regular_start_x = 0
    local elite_start_x = 0
    local elite_start_z = 0
    local back_start_x = -(back_width / 2)
    local back_start_z = 0
    local front_width = 0
    if (ELITES_BEHIND_REGULARS) then
        regular_start_x = -(regular_width / 2)
        if (regular_count > 0) then
            elite_start_z = -(regular_depth + elite_size / 2 + TYPE_SPACING)
            if (elite_count > 0) then
                back_start_z = elite_start_z - (elite_depth + back_size / 2 + TYPE_SPACING)
            else
                back_start_z = -(regular_depth + back_size / 2 + TYPE_SPACING)
            end
        elseif (elite_count > 0) then
            back_start_z = -(elite_depth + back_size / 2 + TYPE_SPACING)
        end
        elite_start_x = -(elite_width / 2)
    else
        local front_width = regular_width + elite_width
        if (regular_count > 0 and elite_count > 0) then
            front_width = front_width + TYPE_SPACING + (regular_size + elite_size) / 2
        end
        regular_start_x = -(front_width / 2)
        if (regular_count > 0 or elite_count > 0) then
            back_start_z = -(math.max(regular_depth, elite_depth) + back_size / 2 + TYPE_SPACING)
        end
        local center_gap = 0
        if (regular_count > 0) then
            center_gap = regular_width + (regular_size + elite_size + TYPE_SPACING) / 2
        end
        elite_start_x = -(front_width / 2) + center_gap
    end

    -- Move the units
    local spin_index = NP_KEY_TO_SPIN_INDEX[np_key]
    local rotation = spin_index * 15
    if (regular_count > 0) then
        local start_pos = vector(regular_start_x, 0, 0):rotateOver("y", rotation)
        -- The max here is to prevent NaNs when the column count is 1. The spacing value isn't used anyway with a single unit but it will break the calcs
        local spacing = regular_width / math.max(regular_columns - 1, 1)
        moveUnits(
            units["regular"],
            regular_count,
            regular_rows,
            regular_columns,
            regular_size,
            spacing,
            start_pos,
            rotation,
            spin_index
        )
    end

    if (elite_count > 0) then
        local start_pos = vector(elite_start_x, 0, elite_start_z):rotateOver("y", rotation)
        local spacing = elite_width / math.max(elite_columns - 1, 1)
        moveUnits(
            units["elite"],
            elite_count,
            elite_rows,
            elite_columns,
            elite_size,
            spacing,
            start_pos,
            rotation,
            spin_index
        )
    end

    if (back_count > 0) then
        local start_pos = vector(back_start_x, 0, back_start_z):rotateOver("y", rotation)
        local spacing = back_width / math.max(back_columns - 1, 1)
        moveUnits(
            units["leader"],
            back_count,
            back_rows,
            back_columns,
            back_size,
            spacing,
            start_pos,
            rotation,
            spin_index
        )
    end
end

function onScriptingButtonDown(index, player_color)
    -- Bails out if not a player
    if (player_color ~= "Red" and player_color ~= "Yellow" and player_color ~= "Blue" and player_color ~= "Green") then
        return
    end

    local holding = Player[player_color].getHoldingObjects()
    if (index == 5) then
        if (#holding ~= 0) then
            Player[player_color].broadcast(--[[ui:army.return]]"Returning all units to the board", MESSAGE_COLOUR)
            returnAllToBoard(player_color)
        end
    elseif (index == 10) then
        local enabled = not PLAYER_SETTINGS[player_color]["target_friendly_units"]
        PLAYER_SETTINGS[player_color]["target_friendly_units"] = enabled
        if (enabled) then
            Player[player_color].broadcast(--[[ui:army.friendly]]"Targeting friendly units", MESSAGE_COLOUR)
        else
            Player[player_color].broadcast(--[[ui:army.enemy]]"Targeting enemy units", MESSAGE_COLOUR)
        end
    else
        if (#holding ~= 0) then
            arrangeHeldUnits(index, player_color, holding)
        end
    end
end

-- END OF ARMY FORMATION SCRIPT v7 =================================================================================================================

-- ARMY COUNTING SCRIPT v2
-- Settings
local FP_COLOUR = { 0.6, 0.6, 1 }
local SA_COLOUR = { 1.0, 0.6, 0.6 }
local NOTES_COLOUR = { 0.9, 0.9, 0.9 }
local WARNING_COLOUR = { 0.9, 0.9, 0.1 }
local USE_SHORT_NOTES = true

addHotkey(
    --[[ui:army.count]]"Count Selected Units",
    function (player_color, hovered_object, pointer_position, is_key_up)
        countSelectedUnits(player_color)
    end
)

local CHARACTER_DB = {
    ["Aragorn"] = {
        leadership = 2,
        bonus_strength = 1,
        note = --[[ui:army.aragorn]]"Aragorn: Heir to Isildur - +1 Combat Strength",
        short_note = --[[ui:army.aragornShort]]"Aragorn - +1 Strength"
    },
    ["Boromir: Son of Denethor"] = {
        leadership = 1,
        bonus_strength = 1,
        note = --[[ui:army.boromir]]"Boromir: Son of Denethor - +1 Combat Strength",
        short_note = --[[ui:army.boromirShort]]"Boromir - +1 Strength"
    },
    ["Boromir: Captain General of Gondor"] = {
        leadership = 1,
        possible_bonus_strength = 1,
        note = --[[ui:army.captain]]"Boromir: Captain General of Gondor - +1? Combat Strength",
        short_note = --[[ui:army.captainShort]]"Boromir - +1? Strength"
    },
    ["LordElrond"] = {
        leadership = 2,
        note = --[[ui:army.elrond]]"Lord Elrond: Keeper of Vilya - Elven Elites are Leaders",
        short_note = --[[ui:army.elrondShort]]"Lord Elrond - Elven Elites are Leaders"
    },
    ["GandalfTheWhite"] = {
        leadership = 1,
        note = --[[ui:army.white]]"Gandalf the White: Emissary from the West -  May forfeit 1 Leadership to cancel Nazgul Leadership",
        short_note = --[[ui:army.whiteShort]]"Gandalf the White -  Forfeit 1 Leadership to cancel Nazgul Leadership"
    },
    ["Gandalf the Grey: The Grey Wanderer"] = {
        leadership = 1,
        bonus_strength = 1,
        note = --[[ui:army.grey]]"Gandalf the Grey: The Grey Wanderer - +1 Combat Strength",
        short_note = --[[ui:army.greyShort]]"Gandalf the Grey - +1 Strength"
    },
    ["Gandalf the Grey: Keeper of Narya"] = {
        leadership = 1,
        note = --[[ui:army.narya]]"Gandalf the Grey: Keeper of Narya",
        short_note = --[[ui:army.naryaShort]]"Gandalf the Grey"
    },
    ["Gimli: Son of Gloin"] = {
        leadership = 1,
        bonus_strength = 1,
        note = --[[ui:army.gimli]]"Gimli: Son of Gloin - +1 Combat Strength",
        short_note = --[[ui:army.gimliShort]]"Gimli - +1 Strength"
    },
    ["Gimli: Dwarven Lord"] = {
        leadership = 1,
        possible_bonus_strength = 1,
        note = --[[ui:army.lord]]"Gimli: Dwarven Lord - +1? Combat Strength",
        short_note = --[[ui:army.lordShort]]"Gimli - +1? Strength"
    },
    ["Gothmog"] = {
        leadership = 1,
        note = --[[ui:army.gothmog]]"Gothmog: Lieutenant of Morgul",
        short_note = --[[ui:army.gothmogShort]]"Gothmog"
    },
    ["LadyGaladriel"] = {
        leadership = 2,
        note = --[[ui:army.galadriel]]"Lady Galadriel: Keeper of Nenya",
        short_note = --[[ui:army.galadrielShort]]"Lady Galadriel"
    },
    ["Legolas: Son of Thranduil"] = {
        leadership = 1,
        bonus_strength = 1,
        note = --[[ui:army.legolas]]"Legolas: Son of Thranduil - +1 Combat Strength",
        short_note = --[[ui:army.legolasShort]]"Legolas - +1 Strength"
    },
    ["Legolas: Elven Prince"] = {
        leadership = 1,
        possible_bonus_strength = 1,
        note = --[[ui:army.prince]]"Legolas: Elven Prince - +1? Combat Strength",
        short_note = --[[ui:army.princeShort]]"Legolas - +1? Strength"
    },
    ["TheMouthOfSauronBN"] = {
        leadership = 2,
        note = --[[ui:army.voiceBN]]"The Mouth of Sauron: Black Numenorean - Extend siege by one turn without reducing an Elite",
        short_note = --[[ui:army.voiceBNShort]]"The Mouth of Sauron - Extend siege by one turn without reducing an Elite"
    },
    ["Meriadoc Brandybuck: Hobbit Companion"] = {
        leadership = 1,
        note = --[[ui:army.meriadoc]]"Meriadoc Brandybuck: Hobbit Companion",
        short_note = --[[ui:army.meriadocShort]]"Meriadoc"
    },
    ["Meriadoc: Hobbit of the Shire"] = {
        leadership = 1,
        possible_bonus_strength = 1,
        note = --[[ui:army.merry]]"Meriadoc: Hobbit of the Shire - +1? Combat Strength",
        short_note = --[[ui:army.merryShort]]"Meriadoc - +1? Strength"
    },
    ["TheMouthOfSauron"] = {
        leadership = 2,
        note = --[[ui:army.voice]]"The Mouth of Sauron: Lieutenant of Barad-Dur",
        short_note = --[[ui:army.voiceShort]]"The Mouth of Sauron"
    },
    ["Peregrin Took: Hobbit Companion"] = {
        leadership = 1,
        note = --[[ui:army.peregrin]]"Peregrin Took: Hobbit Companion",
        short_note = --[[ui:army.peregrinShort]]"Peregrin"
    },
    ["Peregrin: Hobbit of the Shire"] = {
        leadership = 1,
        possible_bonus_strength = 1,
        note = --[[ui:army.pippin]]"Peregrin: Hobbit of the Shire - +1? Combat Strength",
        short_note = --[[ui:army.pippinShort]]"Peregrin - +1? Strength"
    },
    ["Saruman"] = {
        leadership = 1,
        note = --[[ui:army.saruman]]"Saruman: Corrupted Wizard",
        short_note = --[[ui:army.sarumanShort]]"Saruman"
    },
    ["Strider: Ranger of the North"] = {
        leadership = 1,
        bonus_strength = 1,
        note = --[[ui:army.strider]]"Strider: Ranger of the North - +1 Combat Strength",
        short_note = --[[ui:army.striderShort]]"Strider - +1 Strength"
    },
    ["Strider: Dunadan"] = {
        leadership = 1,
        bonus_strength = 1,
        note = --[[ui:army.dunadan]]"Strider: Dúnadan - +1 Combat Strength",
        short_note = --[[ui:army.striderShort]]"Strider - +1 Strength"
    },
    ["TheBalrog"] = {
        leadership = 3,
        bonus_strength = 2,
        note = --[[ui:army.balrog]]"Balrog: Evil of the Ancient World - +2 Combat Strength",
        short_note = --[[ui:army.balrogShort]]"Balrog - +2 Strength"
    },
    ["TreeBeard"] = {
        leadership = 0,
        possible_bonus_strength = 1,
        note = --[[ui:army.treebeard]]"Treebeard: Tree-herd - +1? Combat Strength",
        short_note = --[[ui:army.treebeardShort]]"Treebeard - +1? Strength"
    },
    ["TheWitchKing"] = {
        leadership = 2,
        note = --[[ui:army.witchKing]]"The Witch-King: The Black Captain - If playing first round Combat Card draw a matching card",
        short_note = --[[ui:army.witchKingShort]]"The Witch-King: First round Combat Card draws a matching card"
    },
    ["TheWitchKingCotR"] = {
        leadership = 1,
        note = --[[ui:army.chief]]"The Witch-King: Chief of the Ring Wraiths",
        short_note = --[[ui:army.chiefShort]]"The Witch-King"
    }
}

local function countUnitsForSide(selected, side_to_count, skip_empty)
    local info = {
        total_hp = 0,
        regulars = 0,
        elites = 0,
        leaders = 0,
        nazgul = 0,
        characters = 0,
        leadership = 0,
        bonus_strength = 0,
        possible_bonus_strength = 0,
        faction = {
            dead_men = { qty = 0, note = --[[ui:army.deadMen]]"Dead Men" },
            ents = { qty = 0, note = --[[ui:army.ents]]"Ents" },
            eagles = { qty = 0, note = --[[ui:army.eagles]]"Eagles" },
            spiders = { qty = 0, note = --[[ui:army.spiders]]"Spiders" },
            corsairs = { qty = 0, note = --[[ui:army.corsairs]]"Corsairs" },
            dunlendings = { qty = 0, note = --[[ui:army.dunlendings]]"Dunlendings" }
        },
        has_faction_units = false,
        dead_men = 0,
        ents = 0,
        eagles = 0,
        spiders = 0,
        corsairs = 0,
        dunlendings = 0,
        saruman_leaders = {},
        character_notes = {},
        number_of_locs = 0,
        max_loc_name = "",
        max_loc_count = 0,
        min_loc_name = "",
        min_loc_count = 10000
    }

    local panel = getObjectFromGUID(GamePanelID)
    local variants = {}
    for _, guid in ipairs(IDsBase.CompanionCards) do
        local role = IDsBase.CardCompanions[guid]
        if role then variants[role] = IDsBase.CompanionOptions[guid] end
    end
    -- Check the Shadow seats even when a Free Peoples player counts the enemy.
    local teamShadow = side_to_count == "sa" and panel.call("IsTeamPlayer", { color = "Red" })
    local sarumanInPlay
    local locations = {}

    for _, obj in pairs(selected) do
        local desc = obj.getDescription()
        local name = unitRole(desc)
        if (getSide(desc) == side_to_count and string.find(desc, "Card;") == nil) then
            local location = GetGridRegion({ Position = obj.getPosition() })
            if (string.find(desc, "Regular;") ~= nil) then
                table.insert(locations, location)
                info.regulars = info.regulars + 1
                info.total_hp = info.total_hp + 1
            elseif (string.find(desc, "Elite;") ~= nil) then
                table.insert(locations, location)
                info.elites = info.elites + 1
                info.total_hp = info.total_hp + 2
                if name == "IsengardElite" or (teamShadow and name == "HaradrimElite") then
                    if sarumanInPlay == nil then
                        sarumanInPlay = panel.call("InPlay", { Role = "Saruman", Description = "Minion;" })
                    end
                    if sarumanInPlay then
                        info.leaders = info.leaders + 1
                        info.leadership = info.leadership + 1
                        info.saruman_leaders[name] = true
                    end
                end
            elseif (string.find(desc, "Leader;") ~= nil) then
                table.insert(locations, location)
                info.leaders = info.leaders + 1
                info.leadership = info.leadership + 1
                if (string.find(desc, "Nazgul;") ~= nil) then
                    info.nazgul = info.nazgul + 1
                end
            elseif (string.find(desc, "DeadMen;") ~= nil) then
                table.insert(locations, location)
                info.faction.dead_men.qty = info.faction.dead_men.qty + 1
                info.has_faction_units = true
            elseif (string.find(desc, "Ents;") ~= nil) then
                table.insert(locations, location)
                info.faction.ents.qty = info.faction.ents.qty + 1
                info.has_faction_units = true
            elseif (string.find(desc, "Eagles;") ~= nil) then
                table.insert(locations, location)
                info.faction.eagles.qty = info.faction.eagles.qty + 1
                info.has_faction_units = true
            elseif (string.find(desc, "Spiders;") ~= nil) then
                table.insert(locations, location)
                info.faction.spiders.qty = info.faction.spiders.qty + 1
                info.has_faction_units = true
            elseif (string.find(desc, "Corsairs;") ~= nil) then
                table.insert(locations, location)
                info.faction.corsairs.qty = info.faction.corsairs.qty + 1
                info.has_faction_units = true
            elseif (string.find(desc, "Dunlendings;") ~= nil) then
                table.insert(locations, location)
                info.faction.dunlendings.qty = info.faction.dunlendings.qty + 1
                info.has_faction_units = true
            else
                local role = figureRole(obj)
                local char = CHARACTER_DB[variants[role] or role]
                if char then
                    table.insert(locations, location)
                    if (char.leadership ~= nil) then
                        info.leadership = info.leadership + char.leadership
                    end
                    if (char.bonus_strength ~= nil) then
                        info.bonus_strength = info.bonus_strength + info.bonus_strength
                    end
                    if (char.poss_strength ~= nil) then
                        info.possible_bonus_strength = info.possible_bonus_strength + char.possible_bonus_strength
                    end
                    if (USE_SHORT_NOTES) then
                        table.insert(info.character_notes, char.short_note)
                    else
                        table.insert(info.character_notes, char.note)
                    end
                    info.characters = info.characters + 1
                end
            end
        end
    end

    if skip_empty and #locations == 0 then return end

    -- Count up locations of each unit
    local location_counts = {}
    for _, location in ipairs(locations) do
        if location_counts[location] == nil then
            location_counts[location] = 1
            info.number_of_locs = info.number_of_locs + 1
        else
            location_counts[location] = location_counts[location] + 1
        end
    end

    -- Determine location with most units and location with least
    for loc_name, loc_count in pairs(location_counts) do
        if (loc_count > info.max_loc_count) then
            info.max_loc_name = loc_name
            info.max_loc_count = loc_count
        end
        if (loc_count < info.min_loc_count) then
            info.min_loc_name = loc_name
            info.min_loc_count = loc_count
        end
    end

    printArmyInfo(side_to_count, info)
    setDiceRoller(side_to_count, info)
end

function countSelectedUnits(player_color)
    local settings = PLAYER_SETTINGS[player_color]
    if not settings and player_color ~= "Black" then return end
    local player = Player[player_color]
    if not player then return end
    local selected = player.getSelectedObjects()
    if player_color == "Black" then
        -- The GM can select both armies without targeting a friendly side.
        countUnitsForSide(selected, "fp", true)
        countUnitsForSide(selected, "sa", true)
        return
    end
    local player_is_sa = player_color == "Red" or player_color == "Yellow"
    local count_shadow = player_is_sa == settings.target_friendly_units
    countUnitsForSide(selected, count_shadow and "sa" or "fp")
end

function printArmyInfo(side_to_count, info)
    local side = side_to_count == "sa" and --[[ui:army.shadow]]"SA" or --[[ui:army.free]]"FP"
    local colour = FP_COLOUR
    if (side_to_count == "sa") then
        colour = SA_COLOUR
    end

    if (info.total_hp == 0 and #info.character_notes == 0 and info.leadership == 0 and not info.has_faction_units) then
        printToAll(--[[text:army.noArmy]]"No " .. side .. " Army Found"--[[/text]], colour)
        return
    end

    local possible_bonus_strength = ""
    if (info.possible_bonus_strength > 0) then
        possible_bonus_strength = "+"
    end

    printToAll(--[[text:army.header]]"━━━━  " .. side .. " ARMY INFO  ━━━━"--[[/text]], colour)
    printToAll(--[[text:army.location]]"Location: " .. mapCaption(info.max_loc_name)--[[/text]], colour)
    printToAll(
        --[[text:army.composition]]"R/E/L: " .. info.regulars .. "/" .. info.elites .. "/" .. info.leaders .. "      Size: " .. (info.regulars + info.elites) .. "/10"--[[/text]],
        colour
    )
    printToAll(
        --[[text:army.stats]]"Strength: " .. (info.regulars + info.elites + info.bonus_strength) .. possible_bonus_strength .. "    Leadership: " .. info.leadership--[[/text]],
        colour
    )
    if (side_to_count == "sa") then
        printToAll(--[[text:army.commanders]]"Minions: " .. info.characters .. "        Nazgul: " .. info.nazgul--[[/text]], colour)
    else
        printToAll(--[[text:army.companions]]"Companions: " .. info.characters--[[/text]], colour)
    end
    if (info.number_of_locs >= 3) then
        printToAll(--[[ui:army.several]]"Warning: Selection contains units in multiple locations", WARNING_COLOUR)
    elseif (info.max_loc_name ~= info.min_loc_name) then
        printToAll(--[[text:army.second]]"Warning: Selection also contains units in " .. mapCaption(info.min_loc_name)--[[/text]], WARNING_COLOUR)
    end

    -- Fill out notes section
    local notes = ""

    for _, faction in pairs(info.faction) do
        if (faction.qty > 0) then
            if (notes == "") then
                notes = "  ● " .. faction.qty .. " " .. faction.note
            else
                notes = notes .. "\r\n  ● " .. faction.qty .. " " .. faction.note
            end
        end
    end

    if info.saruman_leaders.IsengardElite then
        table.insert(info.character_notes, --[[ui:army.isengard]]"Saruman is in play - Isengard Elites are Leaders")
    end
    if info.saruman_leaders.HaradrimElite then
        table.insert(info.character_notes, --[[ui:army.haradrim]]"Saruman is in play - Southron/Easterling Elites are Leaders")
    end
    for _, note in pairs(info.character_notes) do
        if (notes == "") then
            notes = "  ● " .. note
        else
            notes = notes .. "\r\n  ● " .. note
        end
    end
    if (notes ~= "") then
        printToAll(notes, NOTES_COLOUR)
    end
    -- Small lie below, but it will be!
    printToAll(--[[text:army.configured]]side .. " dice roller has been set"--[[/text]], colour)
    printToAll("━━━━━━━━━━━━━━━━━━━━\r\n", colour)
end

function setDiceRoller(side_to_count, info)
    local strength = math.min(info.regulars + info.elites + info.bonus_strength, 5)
    local leadership = math.min(info.leadership, 5)
    local roller_guid = "4b6f4c"
    if (side_to_count == "sa") then
        roller_guid = "92a611"
    end
    getObjectFromGUID(roller_guid).call("switchToCombat", { Strength = strength, Leadership = leadership })
end

function SettlementsAreFlat()
    local preferencesPanel = getObjectFromGUID("c35be9")
    local settings = preferencesPanel.getTable("Settings")
    return settings.SettlementsType == "Flat"
end

function SetTokenRotation(Token, IsActive)
    local zRotation = 0
    if not IsActive then
        zRotation = 180
    end
    Token.setRotation({ 0, 135, zRotation })
end

function ShowInformationText(text)
    getObjectFromGUID(GamePanelID).call("ShowInformationText", text)
end

-- Legacy saves retained only the hand zones selected during setup.
function GetHandSeats()
    local seats = {}
    for guid, color in pairs(handColors) do
        seats[color] = getObjectFromGUID(guid) ~= nil
    end
    return seats
end

-- The cube description survives saves and is available before object onLoad handlers finish.
function RestoreMute()
    local cube = getObjectFromGUID(SoundCubeID)
    Mute = not cube or cube.getDescription():find("Muted;", 1, true) ~= nil
    return Mute
end

function SetMute(params)
    local cube = getObjectFromGUID(SoundCubeID)
    Mute = not cube or params.muted
    if cube then
        cube.setDescription(Mute and "SoundCube;Muted;" or "SoundCube;")
    else
        printToAll(--[[ui:misc.sound]]"Sound Cube is missing so sounds are Muted.")
    end

    local preferences = getObjectFromGUID("c35be9")
    if preferences and not params.fromPreferences then preferences.call("SyncSound") end
    local panel = getObjectFromGUID(GamePanelID)
    if panel and panel.getVar("Step") == "BeginMenu" then
        panel.setVar("NextStep", "BeginMenu")
        panel.setVar("Step", "")
    end
    return Mute
end
