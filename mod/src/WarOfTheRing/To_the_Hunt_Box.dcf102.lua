require('!/DiceRole')
-- luacheck: read globals diceRole diceCaption
local shadowRollerId = "92a611"

local function huntDice(zone, currentDie)
    local eyes, previousMoves = 0, 0
    for _, object in ipairs(zone.getObjects()) do
        local description = object.getDescription()
        if object.getGUID() ~= currentDie.getGUID() and description:find("Dice;", 1, true) then
            if description:find("Shadow;", 1, true) or tostring(object.getRotationValue()):find("Eye", 1, true) then
                eyes = eyes + 1
            elseif description:find("FreePeoples;", 1, true) then
                previousMoves = previousMoves + 1
            end
        end
    end
    return math.min(5, eyes), math.max(2, 6 - previousMoves)
end

local function huntRerolls(bearers)
    local region = Global.call("ReadTag", { Var = "Region", Text = bearers.getGMNotes(), Default = "" })
    local location = Global.getTable("Regions")[region]
    if not location then
        printToAll(--[[ui:hunt.where]]"Could not determine the Ring-bearer's region.")
        return 0
    end

    local rerolls = 0
    if location.Control == "Shadow" and location.Settlement == "Stronghold" then
        rerolls = 1
        printToAll(--[[ui:hunt.fort]]"The Ring-Bearers are in a Shadow Controlled Stronghold.")
    end

    -- Match a complete region tag. Siege boxes use the same name with a Stronghold suffix.
    local regionTag = "Region:" .. region .. ";"
    local siegeTag = "Region:" .. region .. " Stronghold;"
    local ids = Global.call("GetIDs")
    local nazgul, army = false, false
    for _, object in ipairs(getAllObjects()) do
        local notes = object.getGMNotes()
        if notes:find(regionTag, 1, true) or notes:find(siegeTag, 1, true) then
            local description = object.getDescription()
            if description:find("Shadow;", 1, true) then
                local role = ids.TemplateRoles[object.getGUID()] or description:match("Role:(%w+);")
                if description:find("Nazgul;", 1, true) or role == "TheWitchKing" or role == "TheWitchKingCotR" then
                    nazgul = true
                elseif description:find("Regular;", 1, true) or description:find("Elite;", 1, true) then
                    army = true
                end
            end
        end
        if nazgul and army then break end
    end
    if nazgul then
        printToAll(--[[ui:hunt.nazgul]]"A Nazgul is in the same region as The Ring Bearers.")
        rerolls = rerolls + 1
    end
    if army then
        printToAll(--[[ui:hunt.army]]"A shadow Army Unit is in the same region as The Ring Bearers.")
        rerolls = rerolls + 1
    end
    return rerolls
end

local function prepareHunt(bearers, currentDie)
    local roller = getObjectFromGUID(shadowRollerId)
    local zone = getObjectFromGUID(Global.getVar("HuntBoxZoneID"))
    if not roller or not zone then
        printToAll(--[[ui:hunt.manual]]"Hunt panel or Hunt Box unavailable. Resolve the Hunt manually.")
        return
    end
    local count, target = huntDice(zone, currentDie)
    if count == 0 then
        printToAll(--[[ui:hunt.eyes]]"No Eyes in the Hunt Box. No Hunt roll is required.")
        return
    end
    roller.call("switchToHunt", { HuntLevel = count, ToHit = target, ReRolls = huntRerolls(bearers) })
end

function onCollisionEnter(collision_info)
    local collisionObject = collision_info.collision_object
    local description = collisionObject.getDescription()
    if not description:find("Dice;", 1, true) or not description:find("FreePeoples;", 1, true) then
        return
    end

    local fellowshipToken = getObjectFromGUID("6b62ef")
    local fellowshipIsHidden = fellowshipToken.getRotation().z < 90 or fellowshipToken.getRotation().z > 270

    if not fellowshipIsHidden then
        broadcastToAll(--[[ui:fellowship.stop]]"Warning: Fellowship cannot move while revealed.", { 1, 1, 0 })
        return
    end

    local IDs = Global.call("GetIDs")
    local id = IDs.Companions.TheRingBearers
    local ringBearersObj = id and getObjectFromGUID(id)
    if not ringBearersObj then printToAll(--[[ui:fellowship.missingFigure]]"Missing Companions.TheRingBearers") return end

    --if ring-bearers are not on the mordor track
    local isOnMtDoomTrack = string.find(ringBearersObj.getGMNotes(), "Mount Doom") ~= nil
    if not isOnMtDoomTrack then
        local OldValue = math.floor((fellowshipToken.getPosition().x - 5.0) / 1.58)
        if OldValue < 0 then OldValue = 0 elseif OldValue > 12 then OldValue = 12 end
        fellowshipToken.setPositionSmooth(
            { fellowshipToken.getPosition().x + 1.6, 1.01, 23.2 }, false, false)
        broadcastToAll(
            --[[text:fellowship.progress]]"The Fellowship moved on the Fellowship Track from " ..
            tostring(OldValue) .. " to " .. tostring(OldValue + 1) .. "."--[[/text]], { 1, 1, 0 })

        prepareHunt(ringBearersObj, collisionObject)
    else
        broadcastToAll(--[[ui:fellowship.mordor]]"The Fellowship is attempting to move on the Mordor Track.", { 1, 1, 0 })
    end

    local die = diceRole(collisionObject)
    if die == "FreePeoplesAction" or die == "FreePeoplesFaction" or die == "Vilya" or die == "Nenya" or die == "Narya" then
        if string.find(collisionObject.getGMNotes(), "Played;") == nil then
            collisionObject.setGMNotes("Played;")
            printToAll(
                --[[text:faces.fp]]"\nFree Peoples played: " .. diceCaption(collisionObject.getRotationValue()) .. " " .. collisionObject.getName() .. "."--[[/text]], { 0.4, 0.4, 1 })
        end
    end

    --add dice to the freepeoples huntbox table
    local GamePanel = getObjectFromGUID(Global.getVar("GamePanelID"))
    GamePanel.call("AddFreePeopleDiceToHunt", collisionObject)

    local Spots = GamePanel.getTable("Spots")
    local Placed = false

    --get next open spot in the hunt box and place the die there
    for I = 1, #Spots.FreePeoplesHuntBoxDice do
        local OK = true
        for _, Obj in pairs(Physics.cast({ origin = { Spots.FreePeoplesHuntBoxDice[I][1], 1.5, Spots.FreePeoplesHuntBoxDice[I][3] }, direction = { 0, 1, 0 }, size = { 1, 1, 1 }, orientation = { 0, 0, 0 }, type = 3, max_distance = 0, debug = false })) do
            if string.find(Obj.hit_object.getDescription(), "Dice;") ~= nil then
                OK = false
                break
            end
        end
        if OK then
            Placed = true
            collisionObject.setPositionSmooth(Spots.FreePeoplesHuntBoxDice[I], false, true)
            collisionObject.setRotation({ collisionObject.getRotation().x, 0,
                collisionObject.getRotation().z })
            break
        end
    end

    if not Placed then
        --just drop it above the hunt box
        collisionObject.setPositionSmooth({ -34, 5, -22 }, false, false)
    end
end
