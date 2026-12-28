local loading = true
local victoryAnnounced = false
local oldValue = 0

local function corruption()
    local value = math.floor((self.getPosition().x - 5.0) / 1.58)
    return math.max(0, math.min(12, value))
end

-- A drop, repeated collisions and arrival at the Crack can all report the same victory.
function CheckCorruptionVictory()
    local won = corruption() == 12
    if won and not victoryAnnounced then
        broadcastToAll(--[[ui:misc.dark]]"Shadow Victory Detected!\n(Corruption of the Ring-bearers)", { 1, 1, 0 })
        Global.call("PlaySound", { ID = 38 })
    end
    victoryAnnounced = won
    return won
end

function onLoad()
    Wait.frames(function () loading = false end, 2)
end

function onPickUp()
    oldValue = corruption()
end

function onDrop(player_color)
    CheckCorruptionVictory()
    local previous = oldValue
    Wait.time(function ()
        local value = corruption()
        local panel = getObjectFromGUID("6158a0")
        if panel then panel.setVar("CorruptionTrack", value) end
        if previous ~= value then
            broadcastToAll(
                --[[text:misc.corrupt]]player_color .. " Player moved the Corruption Counter from " .. previous .. " to " .. value .. "."--[[/text]],
                { 1, 1, 0 })
        end
    end, 0.5)
end

function onCollisionEnter()
    if not loading then CheckCorruptionVictory() end
end
