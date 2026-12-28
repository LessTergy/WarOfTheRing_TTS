require('!/DiceRole')
-- luacheck: read globals diceRole diceCaption
function onCollisionEnter(collision_info)
    local collisionObject = collision_info.collision_object
    local die = diceRole(collisionObject)
    if die == "ShadowAction" or die == "ShadowFaction" or die == "Balrog" or die == "Gothmog" then
        if Global.getVar("Phase") == 5 then
            if string.find(collisionObject.getGMNotes(), "Played;") == nil then
                collisionObject.setGMNotes("Played;")
                printToAll(--[[text:faces.shadow]]"\nShadow played: " .. diceCaption(collisionObject.getRotationValue()) .. " " .. collisionObject.getName() .. "."--[[/text]], { 1, 0.4, 0.4 })
            end
        else
            collisionObject.setGMNotes("")
        end
    end
end
