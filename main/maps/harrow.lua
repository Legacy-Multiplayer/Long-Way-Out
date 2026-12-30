-- Harrow Cut: laundry, station, rail yard, church, fuel for the lift bridge, lock house. What the fields mean stands in
-- maps.lua.
local Loot = require("game.loot")
local Story = require("game.story")

local CHURCH = { x = 48, y = -8.6, h = 3.6 }
local ENGINE = { x = -73, y = 11.2, h = 3.1 }
local FUEL = { { -71, 54 }, { -26, 55 }, { -58, -17 }, { -25, 2 }, { -4, 43 }, { -20, 23 }, { -57, 34 }, { 18, 29 } }

-- the fuel cans: one each at a time, on the back, so there is a hand free for the gun
local function putCan(m, x, y)
    local can = { x = x, y = y }
    can.object = m.put(m.model("hc_can"), x, y, m.floor(x, y), math.random(0, 359))
    can.label = createWorldLabel(
        "Fuel", 0xF0A030FF, m.origin.x + x, m.origin.y + y, m.origin.z + m.floor(x, y) + 1, 45, m.dimension, false
    )
    m.cans[#m.cans + 1] = can
end

local function takeCan(m, can)
    for i = #m.cans, 1, -1 do
        if m.cans[i] == can then
            table.remove(m.cans, i)
        end
    end
    m.takeAway(can.object)
    removeWorldLabel(can.label)
end

local function shoulder(m, id)
    local x, y, z = getPlayerCoordinates(id)
    local o = createWorldObject(m.model("hc_can"), x, y, z, 0, 0, 0, 80, m.dimension)
    if isWorldObjectValid(o) then
        attachWorldObjectToPlayer(o, id, -0.12, -0.27, 0.01, -1.6, 87.4, -2.7, 3)
    end
    m.players[id].can = o
end

local function putDown(m, id)
    local s = m.players[id]
    if not s or not s.can then return false end
    if isWorldObjectValid(s.can) then
        removeWorldObject(s.can)
    end
    s.can = nil
    return true
end

local function clearCans(m)
    for id in pairs(m.players) do
        putDown(m, id)
    end
    for i = #(m.cans or {}), 1, -1 do
        takeCan(m, m.cans[i])
    end
    m.cans, m.filled = {}, 0
end

return {
    name = "Harrow Cut",
    folder = "harrow",
    firstModel = 173401,
    data = require("maps.data.harrow"),
    pictures = { "harrow1", "harrow2", "harrow3" },
    story = Story.harrow,
    notes = Loot.notes.harrow,
    pay = 1.4,
    about = "The way north goes under the hill and over the water. Cross the station, wake the church bell and bring the lift bridge down.",
    night = {
        sceneBrightness = 1.0, ambientBrightness = 0.35, entityAmbientBrightness = 0.75, directionalBrightness = 0.15,
        ambientColor = 0x566B78FF, skyColor = 0x070C10FF, farClip = 320, fogStart = 35,
    },
    start = { x = -113, y = -56, name = "the laundry" },
    checkpoint = {
        x = 43, y = 25, name = "St. Brannoc church", step = "fuel",
        open = { doorA = true, church = true, side = true, altar = true },
    },
    finish = { box = { -119.8, 8.2, -106.6, 23.8 }, door = { x = -106.15, y = 16 }, radio = "safe" },
    won = { doorB = false },
    refill = {
        { x = -117.5, y = -53, z = 0.3 }, { x = -88, y = -36.2, z = 0.3 }, { x = 106.5, y = 18.4, z = 0.3 },
        { x = 47.5, y = 28, z = 0.3 }, { x = -70, y = 6, z = 0.18 },
    },
    crates = {
        {
            -117.6, -59.3, "Weapon crate", "gun shotgun, gun smg, gun rifle, gun shotgun, gun smg, gun rifle", 2977,
            -0.12,
        },
        { -114.4, -60.6, "First aid box", "medkit, medkit, medkit, medkit, pills, pills", 1271, 0.34 },
        { -110.5, -60.8, "Laundry bag", "bomb, cash, note 1", 1264, 0.46 },
        {
            -94, -40.5, "Under the counter", "gun ak 2, gun combat 2, gun uzi 2, gun deagle 2, bomb, note 2", 2977,
            -0.12,
        },
        {
            113, 17.5, "Signalman's locker",
            "gun sniper 2, gun rifle 2, gun country 3, gun silenced 2, medkit, bomb, note 4", 2977, -0.12, nil, 90,
        },
        {
            37.5, 27.6, "Vestry cupboard", "gun ak 3, gun combat 3, gun rifle 3, medkit, medkit, pills, bomb, note 5",
            2977, -0.12,
        },
    },
    parts = {
        {
            key = "doorA", model = "cw_door", x = -106.15, y = -55.5, z = 0.12, move = { 0, 2.1 },
            shut = { -107.4, -57.1, -105.4, -53.9 }, sound = "door",
        },
        {
            key = "doorB", model = "cw_door", x = -106.15, y = 16, z = 0.12, move = { 0, 2.1 },
            shut = { -107.4, 14.4, -105.4, 17.6 }, sound = "door", open = true,
        },
        {
            key = "church", model = "hc_oak4", x = 48, y = -7.85, z = 0.12, turn = 90, move = { 4.1, 0 },
            shut = { 45.4, -9, 50.6, -6.9 }, sound = "door",
        },
        {
            key = "side", model = "hc_oak3", x = 53.85, y = 3.5, z = 0.12, move = { 0, -3.1 },
            shut = { 52.9, 1.4, 54.9, 5.6 }, sound = "boom",
        },
        {
            key = "altar", model = "hc_oak3", x = 42.5, y = 20.5, z = 0.12, turn = 90, move = { -3.1, 0 },
            shut = { 40.4, 19.4, 44.6, 21.5 }, sound = "door",
        },
        -- a lift bridge: the deck hangs in its towers and comes down while the engine runs
        {
            key = "bridge", model = "hc_bridge", x = -87, y = 16, z = 7, move = { 0, 0, -7 },
            shut = { -98.5, 11, -75.5, 21 }, slow = 7, far = 300,
        },
        {
            key = "boomE", model = "hc_boom", x = -75.7, y = 16, z = 0, move = { 0, 0, 3.2 },
            shut = { -76.5, 11, -75.5, 21 }, sound = "gate",
        },
        {
            key = "boomW", model = "hc_boom", x = -98.3, y = 16, z = 0, move = { 0, 0, 3.2 },
            shut = { -99, 11, -98, 21 },
        },
    },
    lines = { { "tunnel", 14, -62, 40, -33, "yard" }, { "docks", -76, 7, -22, 58, "fuel" } },
    first = "station",
    reset = function(m, checkpoint)
        clearCans(m)
        if not checkpoint then return end
    end,
    -- whoever goes down, dies or leaves puts their can on the ground
    lost = function(m, id)
        local x, y = m.spot(id)
        if putDown(m, id) and x and m.run().step.key == "fuel" then
            local k = m.nav.at(m.origin.x + x, m.origin.y + y)
            local n = k and m.nav.nodes[k]
            putCan(m, n and n.x - m.origin.x or ENGINE.x, n and n.y - m.origin.y or ENGINE.y + 2)
            m.tell("A fuel can was dropped.")
        end
    end,
    list = {
        {
            key = "safe",
            sign = "Open this door",
            phase = "safe",
            goal = { "Get ready", "Take a gun, then open the laundry door" },
            target = { x = -107.6, y = -55.5 },
            marks = { { x = -106.15, y = -55.5, h = 3 } },
            offer = function(_, id, near)
                if near(id, { x = -106.15, y = -55.5 }, 2.6) then
                    return { key = "door", text = "Open the door", move = "door", go = function() return "open" end }
                end
            end,
        },
        {
            key = "station", sign = "Harrow station", phase = "level",
            goal = { "Reach Harrow station", "Along Lantern Street. The gun shop on the way is worth a stop" },
            target = { x = -58, y = -57 }, reach = { -61.5, -63, -30, -29 }, next = "yard", open = { doorA = true },
            radio = "street",
        },
        {
            key = "yard", sign = "Rail yard", phase = "level",
            goal = { "Get to the rail yard", "Through the train tunnel, or the narrow service corridor" },
            target = { x = 84, y = -40 }, reach = { 79, -64, 120, 8 }, next = "church", radio = "station",
        },
        {
            key = "church",
            sign = "Open the church",
            phase = "level",
            goal = { "Open the church", "West of the yard. The door is tied to the bell, so get ready first" },
            target = CHURCH,
            marks = { CHURCH },
            radio = "yard",
            offer = function(m, id, near)
                if near(id, CHURCH, 3) then
                    return {
                        key = "church", text = "Hold to force the church door", ms = 2500, move = "pump",
                        sound = "search", go = function() return "run", function() m.go("bell") end end,
                    }
                end
            end,
        },
        {
            key = "bell",
            sign = "Stay here",
            phase = "holdout",
            hold = 0.8,
            until_ = "until the bell stops",
            goal = { "Hold the church", "The door behind the altar opens when the bell stops" },
            target = { x = 42.5, y = 14 },
            next = "fuel",
            checkpoint = true,
            open = { church = true },
            radio = "bell",
            noise = { "bell", 43, 6 },
            begin = function(m)
                m.sounds("horde", 1)
                m.sounds("bell", 0.6, true)
                m.horde.wake(m.origin.x + 43, m.origin.y + 6, 90)
                -- a few seconds later they come through the side door as well
                createTimer(function()
                    if not m.closed and m.run().step.key == "bell" then
                        m.setParts({ side = true })
                        m.tell("They broke through the side door!")
                    end
                end, 9000, false)
            end,
        },
        {
            key = "fuel",
            sign = "Bring the fuel here",
            phase = "level",
            radio = "fuel",
            goal = {
                "Fuel the bridge engine",
                function(m)
                    return string.format(
                        "%d of %d cans in. They lie around the cottages, the market and the docks", m.filled, m.need
                    )
                end,
            },
            open = { altar = true, side = true },
            begin = function(m)
                clearCans(m)
                local n, spots = 0, {}
                for _ in pairs(m.players) do
                    n = n + 1
                end
                m.need = n > 2 and 4 or 3
                for i, p in ipairs(FUEL) do
                    spots[i] = p
                end
                for _ = 1, m.need + 1 do
                    local p = table.remove(spots, math.random(#spots))
                    putCan(m, p[1], p[2])
                end
            end,
            target = function(m, id)
                local s, x, y = m.players[id], m.spot(id)
                if s.can or not m.cans[1] or not x then return ENGINE end
                local best, bestD
                for _, c in ipairs(m.cans) do
                    local d = (c.x - x)^2 + (c.y - y)^2
                    if not bestD or d < bestD then
                        best, bestD = c, d
                    end
                end
                return best
            end,
            marks = function(m)
                local l = { ENGINE }
                for _, c in ipairs(m.cans) do
                    c.h, c.sign = 2.2, "Fuel can"
                    l[#l + 1] = c
                end
                return l
            end,
            offer = function(m, id, near)
                local s = m.players[id]
                if s.can and near(id, ENGINE, 2.8) then
                    return {
                        key = "pour",
                        text = "Hold to pour the fuel in",
                        ms = 3000,
                        move = "help",
                        sound = "pour",
                        go = function()
                            return "run", function()
                                if not putDown(m, id) then return end
                                m.filled = m.filled + 1
                                m.sounds("levelup", 0.6)
                                if m.filled >= m.need then
                                    m.go("bridge")
                                else
                                    m.tell(string.format("Fuel: %d of %d.", m.filled, m.need))
                                end
                            end
                        end,
                    }
                end
                for _, c in ipairs(m.cans) do
                    if near(id, c, 2) then
                        if s.can then
                            return { key = "full", text = "You can carry one can. Bring it to the bridge engine" }
                        end
                        return {
                            key = "can" .. c.x .. c.y,
                            text = "Take the fuel can",
                            move = "take",
                            go = function()
                                return "run", function()
                                    takeCan(m, c)
                                    shoulder(m, id)
                                    m.sound(id, "drop", 0.8)
                                    m.toast(id, "Bring it to the bridge engine.")
                                end
                            end,
                        }
                    end
                end
            end,
        },
        {
            key = "bridge",
            sign = "Stay here",
            target = ENGINE,
            phase = "holdout",
            hold = 1,
            until_ = "until the bridge is down",
            goal = { "Hold out until the bridge is down", "Stay near the engine and watch each other's backs" },
            next = "escape",
            open = { bridge = true },
            radio = "hold",
            noise = { "generator", -73, 10 },
            begin = function(m)
                clearCans(m)
                m.sounds("horde", 1)
                m.sounds("generator", 0.4, true)
                m.run().smoke = playEffectOnce(
                    FX_SMOKE, m.origin.x - 73, m.origin.y + 9.6, m.origin.z + 2.2, 600000, m.dimension, 0
                )
                m.horde.wake(m.origin.x - 73, m.origin.y + 10, 90)
            end,
            done = function(m) m.setParts({ bridge = true }, true) end,
        },
        {
            key = "escape", sign = "Lock house", phase = "escape", finish = true,
            goal = { "Run for the lock house", "Over the bridge, the green light" }, target = { x = -108.6, y = 16 },
            marks = { { x = -106.15, y = 16, h = 3 } }, open = { boomE = true, boomW = true }, radio = "gate",
            begin = function(m) m.tell("The bridge is down. Run!") end,
        },
    },
}
