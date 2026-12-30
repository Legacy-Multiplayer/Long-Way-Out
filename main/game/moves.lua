-- Every action's animation. These use playPlayerAnimation: GTA runs it as a task, so standing still or being frozen
-- does not wipe it (playPlayerControlledAnimation is overwritten by GTA's own walk and idle; the horde only uses it to
-- run).
local Moves = {}
-- library, clip, loop, freeze on the last frame
local A = {
    search = { "BOMBER", "BOM_Plant_Loop", true },
    searchUp = { "BOMBER", "BOM_Plant_Crouch_Out" },
    shelf = { "INT_SHOP", "shop_shelf", true },
    take = { "MISC", "Case_pickup" },
    grab = { "MISC", "GRAB_R" },
    drop = { "CARRY", "putdwn" },
    heal = { "COP_AMBIENT", "Copbrowse_loop", true },
    pills = { "BAR", "dnk_stndM_loop" },
    fall = { "PED", "KO_shot_front", false, true },
    down = { "SWEET", "Sweet_injuredloop", true },
    getup = { "PED", "getup" },
    help = { "MEDIC", "CPR", true },
    helped = { "PED", "getup_front" },
    pump = { "MISC", "Plunger_01", true },
    door = { "HEIST9", "Use_SwipeCard" },
    knocked = { "PED", "KO_skid_back" },
    cheer = { "ON_LOOKERS", "shout_loop", true },
    scream = { "ON_LOOKERS", "shout_01" },
    pounce = { "PED", "EV_dive" },
    smash = { "RIOT", "RIOT_PUNCHES" },
    fly = { "PARACHUTE", "FALL_SkyDive_Accel", true },
    hover = { "SWIM", "Swim_Tread", true },
    dance = { "DANCING", "dnce_M_a", true },
}
Moves.list = A
local turn = {}

function Moves.play(id, key)
    local a = A[key]
    turn[id] = (turn[id] or 0) + 1
    playPlayerAnimation(id, a[1], a[2], 4.1, a[3] == true, false, false, a[4] == true, 0)
    return turn[id]
end

--- Plays `first`, then `second` unless something else started meanwhile.
function Moves.chain(id, first, ms, second)
    local mine = Moves.play(id, first)
    createTimer(function()
        if turn[id] == mine then
            Moves.play(id, second)
        end
    end, ms, false)
end

function Moves.stop(id)
    turn[id] = (turn[id] or 0) + 1
    stopPlayerAnimation(id)
end

function Moves.forget(id) turn[id] = nil end

--- Something held in the right hand for a while.
function Moves.hold(id, model, ms, dimension, scale)
    local x, y, z = getPlayerCoordinates(id)
    if not x then return end
    local o = createWorldObject(model, x, y, z, 0, 0, 0, 40, dimension)
    if not isWorldObjectValid(o) then return end
    if scale then
        setWorldObjectScale(o, scale)
    end
    attachWorldObjectToPlayer(o, id, 0.08, 0.03, 0, 0, 0, 0, BONE_R_HAND)
    createTimer(function()
        if isWorldObjectValid(o) then
            removeWorldObject(o)
        end
    end, ms, false)
end

return Moves
