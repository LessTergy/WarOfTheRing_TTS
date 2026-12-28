require('!/DiceRole')
-- luacheck: read globals diceRole diceCaption
function onCollisionEnter(collision_info)
    local collisionObject = collision_info.collision_object
    local die = diceRole(collisionObject)
    if die == "FreePeoplesAction" or die == "FreePeoplesFaction" or die == "Vilya" or die == "Nenya" or die == "Narya" then
        if Global.getVar("Phase") == 5 then
            if string.find(collisionObject.getGMNotes(), "Played;") == nil then
                collisionObject.setGMNotes("Played;")
                printToAll(
                    --[[text:faces.fp]]"\nFree Peoples played: " .. diceCaption(collisionObject.getRotationValue()) .. " " .. collisionObject.getName() .. "."--[[/text]],
                    { 0.4, 0.4, 1 })
            end
        else
            collisionObject.setGMNotes("")
        end
    end
end
