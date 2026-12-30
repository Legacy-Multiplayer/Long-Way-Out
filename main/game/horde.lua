-- The horde: spawning, chasing, clawing, dying, and the four special infected. One path field serves every zombie
-- (nav.lua); close to a survivor a zombie leaves it and takes its own place in a ring around them.
local Catalog = require("shop.catalog")
local Moves = require("game.moves")
local Horde = {}

local LIB = "undead"
-- clip name, ground speed the clip was made for, and how fast that kind of zombie moves
local KINDS = {
    { share = 74, clips = { { "run_a", 2.71 }, { "run_b", 2.71 } }, speed = { 2.9, 3.4 }, style = "MOVEMENT_RUN" },
    { share = 16, clips = { { "walk_a", 0.91 }, { "walk_b", 0.98 } }, speed = { 1.0, 1.3 }, style = "MOVEMENT_WALK" },
    { share = 10, clips = { { "shamble", 0.65 } }, speed = { 0.7, 0.9 }, style = "MOVEMENT_WALK" },
}
-- clip, length, when the claw lands (ms)
local CLAWS = { { "claw_a", 770, 350 }, { "claw_b", 1170, 430 }, { "claw_c", 670, 300 } }
local REACH, HIT_REACH, CLOSE = 1.45, 2.0, 5.5
local DAMAGE = { 7, 12 }
local BODY_MS = 7000
local AGAIN_MS = 800 -- GTA's own walk and idle keep replacing a running clip: assert it this often

-- skin, how much a bullet is divided by, speed, clip with its ground speed, glow
local SPECIAL = {
    brute = {
        model = 173112, tough = 16, speed = 3.7, clip = { "run_b", 2.71 }, glow = 0xFF4020FF, sound = "brute",
        coins = 25,
    },
    stalker = {
        model = 173119, tough = 1.6, speed = 5.6, clip = { "run_a", 2.71 }, glow = 0x8040FFFF, sound = "stalker",
        coins = 8,
    },
    screamer = {
        model = 173103, tough = 1.3, speed = 2.2, clip = { "walk_a", 0.91 }, glow = 0xE0F0FFFF, sound = "groan4",
        coins = 8,
    },
    bloater = {
        model = 173101, tough = 1.2, speed = 2.1, clip = { "shamble", 0.65 }, glow = 0x70FF30FF, sound = "bloater",
        coins = 8,
    },
}
Horde.SPECIAL = SPECIAL
local special = {}
for _, k in pairs(SPECIAL) do
    special[k.model] = true
end

-- Wanderers stand about until they see a survivor or hear a shot; the rest of the horde always knows where to go.
local SIGHT, NOISE = 11, 24
-- several hordes can be out at once, each in its own match: who a zombie belongs to
local owner, serial = {}, 0
Horde.owner = owner

--- survivors() returns { { id, x, y, z }, ... } for everyone the horde may hunt: only those on their feet. on.downed()
--- lists the ones lying down; with nobody left standing the horde walks away from them. on: killed(killer, z),
--- sound(name, x, y, range, volume), pin(target, z) -> bool, free(target), smash(target, dx, dy), burst(x, y, z),
--- scream(z)
function Horde.create(nav, dimension, survivors, on)
    local self = { members = {}, alive = 0, pending = 0, anim = "full", damage = 1 }
    local members, bodies = self.members, {}
    local field, fieldKey, targets, clock = {}, "", {}, 0

    local function play(z, clip, speed, loop)
        if self.anim == "native" and loop then
            stopPlayerControlledAnimation(z.id, 8)
            z.clip = clip
            return
        end
        z.clip, z.again = clip, clock + AGAIN_MS
        playPlayerControlledAnimation(z.id, LIB, clip, {
            loop = loop, speed = speed, blendRate = 8,
            layer = self.anim == "full" and ANIMATION_LAYER_FULL or ANIMATION_LAYER_PARTIAL,
        })
    end

    local function gait(z)
        if z.clip ~= z.move[1] or self.anim == "native" then
            play(z, z.move[1], math.min(4, z.speed / z.move[2]), true)
        end
    end

    local function rest(z)
        if z.clip ~= "idle" then
            play(z, "idle", 1, true)
        end
    end

    --- Test switch: "partial", "full" or "native" (GTA's own run and walk).
    function self.setAnim(mode)
        self.anim = mode
        for _, z in pairs(members) do
            z.clip = nil
        end
    end

    --- A spot 22 to 45 m of walking from the ones lying down.
    local function awayFrom(downed)
        local cells = {}
        for _, t in ipairs(downed) do
            cells[#cells + 1] = nav.at(t.x, t.y)
        end
        if not cells[1] then return end
        local far = nav.flow(cells)
        for _ = 1, 400 do
            local k = nav.cells[math.random(#nav.cells)]
            if far[k] and far[k] > 220 and far[k] < 450 then
                local n = nav.nodes[k]
                return { id = -3, x = n.x, y = n.y, z = n.z + 1 }
            end
        end
    end

    local function refreshField()
        targets = survivors()
        if targets[1] then
            self.away = nil
        else
            self.away = self.away or awayFrom(on.downed())
            if self.away then
                targets = { self.away }
            end
        end
        -- a pipe bomb draws everyone who isn't special
        local lure = self.lure
        if lure and clock < lure.till then
            targets = { { id = -2, x = lure.x, y = lure.y, z = lure.z } }
        else
            self.lure = nil
        end
        local goals, parts = {}, {}
        for _, t in ipairs(targets) do
            local k = nav.at(t.x, t.y)
            if k then
                goals[#goals + 1], parts[#parts + 1] = k, k
            end
        end
        table.sort(parts)
        local name = nav.version .. ":" .. table.concat(parts, ",")
        if name ~= fieldKey then
            fieldKey, field = name, #goals > 0 and nav.flow(goals) or {}
        end
    end

    local function hidden(n)
        for _, t in ipairs(targets) do
            if not raycastWorld(dimension, 0, t.x, t.y, t.z + 0.6, n.x, n.y, n.z + 1.4, {
                mask = COLLISION_WORLD + COLLISION_OBJECT,
            }) then
                return false
            end
        end
        return true
    end

    --- An unseen cell between two walking distances (metres) from the nearest survivor; `fits(cell)` can narrow it.
    function self.place(near, far, fits)
        local cells = nav.cells
        for try = 1, 60 do
            local k = cells[math.random(#cells)]
            local d, n = field[k], nav.nodes[k]
            if d and d > near * 10 and d < far * 10 and (not fits or fits(k)) and (try > 55 or hidden(n)) then
                return n, k
            end
        end
    end

    function self.distance(k) return field[k] end

    local function spawnOne(n, awake, kindName)
        serial = serial + 1
        local id = createNPC(string.format("Undead%05d", serial % 100000), 101, n.x, n.y, n.z + 1.0, math.random(
            0, 359
        ), { dimension = dimension, interior = 0 })
        if not doesNPCExist(id) then return false end
        local pick, kind = math.random(100), KINDS[1]
        for _, k in ipairs(KINDS) do
            if pick <= k.share then
                kind = k
                break
            end
            pick = pick - k.share
        end
        local skin
        repeat
            skin = Catalog.zombies[math.random(#Catalog.zombies)].model
        until not special[skin] and (skin ~= Catalog.RARE or math.random(4) == 1)
        local sp = SPECIAL[kindName]
        if sp then
            skin = sp.model
        end
        setPlayerModel(id, skin)
        local speed = sp and sp.speed or kind.speed[1] + math.random() * (kind.speed[2] - kind.speed[1])
        setNPCMovementStyle(id, NPC[sp and "MOVEMENT_RUN" or kind.style])
        setNPCSpeed(id, speed)
        owner[id] = self
        members[id] = {
            id = id, skin = skin, speed = speed, move = sp and sp.clip or kind.clips[math.random(#kind.clips)],
            think = 0, tough = sp and sp.tough or 1, angle = math.random() * math.pi * 2, awake = awake,
            special = sp and kindName, coins = sp and sp.coins, cry = 0,
        }
        if sp then
            local light = createWorldLight(LIGHT_POINT, n.x, n.y, n.z + 1, sp.glow, 5, dimension, 0)
            if light and light >= 0 then
                attachWorldLightToPlayer(light, id, -1, 0, 0.3, 0.6)
            end
        end
        self.alive = self.alive + 1
        if not awake then
            rest(members[id])
        end
        return id
    end

    local function nearest(x, y, z)
        local best, bestD
        for _, t in ipairs(targets) do
            local d = (t.x - x)^2 + (t.y - y)^2 + ((t.z - z) * 2)^2
            if not bestD or d < bestD then
                best, bestD = t, d
            end
        end
        return best, bestD and math.sqrt(bestD)
    end

    local function face(z, x, y, t) setPlayerHeading(z.id, math.deg(math.atan(-(t.x - x), t.y - y)) % 360) end

    local function claw(z, x, y, t, now)
        local c = CLAWS[math.random(#CLAWS)]
        stopNPC(z.id)
        z.path = nil
        face(z, x, y, t)
        -- as a task, or GTA's idle would replace it at once
        z.clip = c[1]
        playPlayerAnimation(z.id, LIB, c[1], 8, false, false, false, false, 0)
        on.sound("attack" .. math.random(3), x, y, 22, 0.8)
        z.busy = now + c[2]
        z.think = z.busy + math.random(80, 350)
        z.claw = { at = now + c[3], target = t.id }
    end

    local function land(z)
        local target = z.claw.target
        z.claw = nil
        for _, t in ipairs(survivors()) do
            if t.id == target then
                local x, y, zz = getNPCCoordinates(z.id)
                if x and (t.x - x)^2 + (t.y - y)^2 <= HIT_REACH^2 and math.abs(t.z - zz) < 1.5 then
                    on.sound("claw" .. math.random(2), t.x, t.y, 16, 0.9)
                    if z.special == "brute" then
                        local d = math.max(0.3, math.sqrt((t.x - x)^2 + (t.y - y)^2))
                        applyEntityDamage(ENTITY_PLAYER, target, 26 * self.damage, ENTITY_NPC, z.id, 0, 3)
                        return on.smash(target, (t.x - x) / d, (t.y - y) / d)
                    end
                    applyEntityDamage(
                        ENTITY_PLAYER, target, math.random(DAMAGE[1], DAMAGE[2]) * self.damage, ENTITY_NPC, z.id, 0, 3
                    )
                end
                return
            end
        end
    end

    -- What each special does before the ordinary chase; true when it took care of this turn.
    local abilities = {}

    function abilities.brute(z, now, x, y)
        if now >= z.cry then
            z.cry = now + math.random(6000, 10000)
            on.sound("brute", x, y, 60, 1)
        end
        if z.path and now >= (z.step or 0) then
            z.step = now + 420
            on.sound("step", x, y, 34, 0.8)
        end
    end

    function abilities.stalker(z, now, x, y, t, d)
        if z.pin then
            local held
            for _, v in ipairs(survivors()) do
                if v.id == z.pin then
                    held = v
                end
            end
            if not held then
                z.pin = nil
                return
            end
            if now >= z.next then
                z.next = now + 850
                playPlayerAnimation(z.id, LIB, "claw_b", 8, false, false, false, false, 0)
                on.sound("claw" .. math.random(2), x, y, 20, 0.9)
                applyEntityDamage(ENTITY_PLAYER, z.pin, 5 * self.damage, ENTITY_NPC, z.id, 0, 3)
            end
            z.think = now + 200
            return true
        end
        if z.leap then
            if d < 1.7 and on.pin(t.id, z) then
                z.leap, z.pin, z.next, z.path = nil, t.id, now + 500, nil
                stopNPC(z.id)
                face(z, x, y, t)
            elseif now > z.leap then
                z.leap = nil
                setNPCSpeed(z.id, z.speed)
            end
            z.think = now + 60
            return true
        end
        if t.id >= 0 and d > 3 and d < 11 and now >= z.cry and nav.clear(x, y, t.x, t.y) then
            z.cry, z.leap, z.path, z.clip = now + 6500, now + 1100, nil, "leap"
            face(z, x, y, t)
            Moves.play(z.id, "pounce")
            on.sound("stalker", x, y, 45, 1)
            moveNPC(z.id, t.x, t.y, t.z, { speed = 13, stoppingDistance = 0.5, collision = true })
            z.think = now + 60
            return true
        end
    end

    function abilities.screamer(z, now, x, y, t, d)
        if z.screaming then
            if now < z.screaming then
                z.think = now + 100
                return true
            end
            z.screaming, z.cry, z.clip = nil, now + 22000, "scream"
            on.scream(z)
        elseif t.id >= 0 and d < 18 and now >= z.cry and nav.clear(x, y, t.x, t.y) then
            stopNPC(z.id)
            face(z, x, y, t)
            Moves.play(z.id, "scream")
            on.sound("screamer", x, y, 90, 1)
            z.path, z.screaming, z.clip = nil, now + 2300, "scream"
            z.think = now + 100
            return true
        end
    end

    function abilities.bloater(z, now, x, y, t, d)
        if now >= z.cry then
            z.cry = now + math.random(3500, 6000)
            on.sound("bloater", x, y, 35, 0.9)
        end
        if t.id >= 0 and d < 2.2 then
            applyEntityDamage(ENTITY_NPC, z.id, 5000, ENTITY_NPC, z.id, 51, 3)
            return true
        end
    end

    local function think(z, now, busy)
        local x, y, zz = getNPCCoordinates(z.id)
        if not x then return end
        local t, d = nearest(x, y, zz)
        if not t then
            if z.clip ~= "idle" then
                stopNPC(z.id)
                rest(z)
            end
            z.path, z.think = nil, now + 700
            return
        end
        if not z.awake then
            if t.id >= 0 and d <= SIGHT and nav.clear(x, y, t.x, t.y) then
                self.wake(x, y, 5)
            else
                rest(z)
                z.think = now + math.random(350, 600)
                return
            end
        end
        if z.special and abilities[z.special](z, now, x, y, t, d) then return end
        if d <= REACH and t.id >= 0 then return claw(z, x, y, t, now) end
        if d <= CLOSE and math.abs(t.z - zz) < 1.2 and nav.clear(x, y, t.x, t.y) then
            -- its own place in a ring around the survivor, so the horde surrounds instead of stacking up
            local a = math.atan(y - t.y, x - t.x)
            local px, py = t.x + math.cos(a + math.sin(z.angle) * 0.5) * 1.0, t.y
                + math.sin(a + math.sin(z.angle) * 0.5) * 1.0
            if not nav.clear(x, y, px, py) then
                px, py = t.x, t.y
            end
            moveNPC(z.id, px, py, t.z, { speed = z.speed, stoppingDistance = 0.25, collision = true })
            gait(z)
            z.path, z.think = nil, now + 220
            return
        end
        -- keep going along a path that is still good
        if z.path and z.path.left > 3 and z.path.field == fieldKey and now < z.path.till then
            z.think = now + 250
            return
        end
        local k = nav.at(x, y)
        local cells = k and nav.descend(field, k, 14, busy) or {}
        local points = {}
        -- the first cell can lie beside or behind a moving zombie: skip it when the second is in plain reach
        local second = cells[2] and nav.nodes[cells[2]]
        local skip = second and nav.clear(x, y, second.x, second.y)
        for i, c in ipairs(cells) do
            local n = nav.nodes[c]
            if i > 1 or not skip then
                points[#points + 1] = { x = n.x, y = n.y, z = n.z + 1.0 }
            end
        end
        if #points == 0 then
            -- a closed door or gate is in the way: wait for it
            stopNPC(z.id)
            rest(z)
            z.path, z.think = nil, now + 900
            return
        elseif setNPCPath(z.id, points, { speed = z.speed, stoppingDistance = 0.4, collision = true }) then
            z.path = { left = #points, field = fieldKey, till = now + 6000 }
            z.think = now + math.random(250, 450)
        else
            z.think = now + 500
        end
        gait(z)
    end

    --- Sends `count` runners at the survivors, a few every tick, from out of sight.
    function self.rush(count, near, far)
        self.pending, self.near, self.far = self.pending + count, near or 22, far or 60
    end

    --- One special, awake, out of sight.
    function self.special(kind, near, far, asleep)
        local n = self.place(near or 24, far or 55)
        local id = n and spawnOne(n, not asleep, kind)
        if id then
            on.sound(SPECIAL[kind].sound, n.x, n.y, 80, 1)
        end
        return id
    end

    --- Releases whoever a stalker holds.
    function self.letGo(target, stun)
        for _, z in pairs(members) do
            if z.pin == target then
                z.pin, z.clip, z.cry = nil, nil, clock + 7000
                if stun then
                    Moves.play(z.id, "knocked")
                    z.busy = clock + 1500
                end
            end
        end
    end

    --- One idle zombie at a cell found with place().
    function self.wander(n) return spawnOne(n, false) end

    --- Wakes every wanderer around a point (a shot, a shout).
    function self.wake(x, y, range)
        range = range or NOISE
        for id, z in pairs(members) do
            if not z.awake then
                local zx, zy = getNPCCoordinates(id)
                if zx and (zx - x)^2 + (zy - y)^2 < range * range then
                    z.awake, z.think = true, 0
                end
            end
        end
    end

    --- Removes zombies left far behind so the living ones stay near the team.
    function self.prune(metres)
        for id, z in pairs(members) do
            local x, y = getNPCCoordinates(id)
            local k = x and nav.at(x, y)
            if k and #targets > 0 and (field[k] or 0) > metres * 10 then
                members[id], owner[id] = nil, nil
                self.alive = self.alive - 1
                destroyNPC(id)
            end
        end
    end

    local lastField = 0

    function self.tick(now)
        clock = now
        if now - lastField >= 350 then
            lastField = now
            refreshField()
        end
        for _ = 1, math.min(2, self.pending) do
            if #targets == 0 or self.away or self.alive >= (self.cap or 60) then break end
            local n = self.place(self.near, self.far)
            if not n or not spawnOne(n, true) then break end
            self.pending = self.pending - 1
        end
        local busy = {}
        for id, z in pairs(members) do
            if not doesNPCExist(id) then
                members[id], owner[id] = nil, nil
                self.alive = self.alive - 1
            else
                if z.claw and now >= z.claw.at then
                    land(z)
                end
                if z.again
                    and now >= z.again
                    and now >= (z.busy or 0)
                    and not z.pin
                    and not z.leap
                    and not z.screaming
                    and self.anim ~= "native"
                    and (z.clip == z.move[1] or z.clip == "idle") then
                    z.again = now + AGAIN_MS + math.random(0, 200)
                    setPlayerControlledAnimationSettings(id, { blendRate = 8 })
                end
                if now >= z.think and now >= (z.busy or 0) then
                    think(z, now, busy)
                end
            end
        end
        while bodies[1] and now >= bodies[1].till do
            local id = table.remove(bodies, 1).id
            if doesNPCExist(id) then
                destroyNPC(id)
            end
        end
    end

    function self.clear()
        self.pending = 0
        local ids = {}
        for id in pairs(members) do
            ids[#ids + 1] = id
        end
        for _, b in ipairs(bodies) do
            ids[#ids + 1] = b.id
        end
        for id in pairs(members) do
            members[id], owner[id] = nil, nil
        end
        bodies, self.alive = {}, 0
        for _, id in ipairs(ids) do
            if doesNPCExist(id) then
                destroyNPC(id)
            end
        end
    end

    function self.died(id, killer)
        local z = members[id]
        if z then
            members[id], owner[id] = nil, nil
            self.alive = self.alive - 1
            stopPlayerControlledAnimation(id, 8) -- let GTA's own fall play
            stopPlayerAnimation(id)
            local x, y, zz = getNPCCoordinates(id)
            if x then
                if z.special == "bloater" then
                    on.burst(x, y, zz)
                else
                    on.sound("die" .. math.random(2), x, y, 25, 0.7)
                end
            end
            if z.pin then
                on.free(z.pin)
            end
            bodies[#bodies + 1] = { id = id, till = getSystemTickCount() + BODY_MS }
            on.killed(killer, z)
        end
    end

    function self.arrived(id)
        local z = members[id]
        if z and z.path then
            z.path.left = z.path.left - 1
        end
    end

    function self.blocked(id)
        local z = members[id]
        if z then
            z.path = nil
            z.think = math.max(z.think, getSystemTickCount() + math.random(150, 400))
        end
    end

    return self
end

addEventHandler("onNPCDeath", function(id, killer)
    if owner[id] then
        owner[id].died(id, killer)
    end
end)
addEventHandler("onNPCReachDestination", function(id)
    if owner[id] then
        owner[id].arrived(id)
    end
end)
addEventHandler("onNPCMovementBlocked", function(id)
    if owner[id] then
        owner[id].blocked(id)
    end
end)

return Horde
