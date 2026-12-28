require('!/DiceRole')
-- luacheck: read globals diceRole diceCaption
function onCollisionEnter(collision_info)
    local collisionObject = collision_info.collision_object
    local die = diceRole(collisionObject)
    if die == "FreePeoplesAction" or die == "FreePeoplesFaction" or die == "Vilya" or die == "Nenya" or die == "Narya" then
        collisionObject.setGMNotes("")
    end
end
