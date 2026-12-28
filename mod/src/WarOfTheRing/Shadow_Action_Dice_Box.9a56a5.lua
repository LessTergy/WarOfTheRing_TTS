require('!/DiceRole')
-- luacheck: read globals diceRole diceCaption
function onCollisionEnter(collision_info)
    local collisionObject = collision_info.collision_object
    local die = diceRole(collisionObject)
    if die == "ShadowAction" or die == "ShadowFaction" or die == "Balrog" or die == "Gothmog" then
        collisionObject.setGMNotes("")
    end
end
