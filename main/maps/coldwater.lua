-- Coldwater: south safe house, hospital, bus depot, north safe house. What the fields mean stands in maps.lua.
local Loot = require("game.loot")
local Story = require("game.story")

local GENERATOR = { x = 88, y = 54.4, h = 2.9 }
return {
    name = "Coldwater",
    folder = "coldwater",
    firstModel = 173201,
    data = require("maps.data.coldwater"),
    pictures = { "street", "depot", "alley" },
    story = Story.coldwater,
    notes = Loot.notes.coldwater,
    about = "Six days after the hospital fell. Get from the south safe house to the north one, through St. Agnes and the bus depot.",
    start = { x = -101.5, y = -53.5, name = "the safe house" },
    checkpoint = {
        x = 38, y = -6, name = "St. Agnes hospital", step = "depot", open = { doorA = true }, radio = "hospital",
    },
    finish = { box = { -75.8, 46.2, -60.5, 59.8 }, door = { x = -60.15, y = 53 }, radio = "safe" },
    won = { doorB = false },
    refill = { { x = -101.2, y = -49.6, z = 0.3 }, { x = -19, y = 1.2, z = 0.3 }, { x = 85.4, y = 55.6, z = 0.3 } },
    crates = {
        {
            -105.5, -49.7, "Weapon crate", "gun shotgun, gun smg, gun rifle, gun shotgun, gun smg, gun rifle", 2977,
            -0.12, nil, 90,
        },
        { -108.2, -51.2, "First aid box", "medkit, medkit, medkit, medkit, pills, pills", 1271, 0.34 },
        { -102.2, -49.6, "Dead man's bag", "bomb, cash, note 1", 2919, 0.34, 0.5 },
    },
    parts = {
        {
            key = "doorA", model = "cw_door", x = -96.15, y = -54, z = 0.12, move = { 0, 2.1 },
            shut = { -97.5, -55.6, -95.4, -52.4 }, sound = "door",
        },
        {
            key = "doorB", model = "cw_door", x = -60.15, y = 53, z = 0.12, move = { 0, 2.1 },
            shut = { -61, 51.5, -59.4, 54.5 }, sound = "door", open = true,
        },
        {
            key = "gate", model = "cw_gate", x = 36, y = 50, z = 0, move = { 0, 8.2 }, shut = { 35, 45, 37, 55 },
            sound = "gate",
        },
    },
    lines = { { "avenue", -57, -12, -8, 12, "hospital" }, { "avenue2", 8, -14, 31, 12, "hospital" } },
    first = "hospital",
    list = {
        {
            key = "safe",
            sign = "Open this door",
            phase = "safe",
            goal = { "Get ready", "Take a gun, then open the safe house door" },
            target = { x = -97.2, y = -54 },
            marks = { { x = -96.15, y = -54, h = 3 } },
            offer = function(_, id, near)
                if near(id, { x = -96.15, y = -54 }, 2.6) then
                    return { key = "door", text = "Open the door", move = "door", go = function() return "open" end }
                end
            end,
        },
        {
            key = "hospital", sign = "St. Agnes hospital", phase = "level",
            goal = { "Reach St. Agnes hospital", "Down Mill Street, then along Ash Avenue" },
            target = { x = 38, y = -4 }, reach = { 31, -13, 45, 11 }, next = "depot", checkpoint = true,
            open = { doorA = true }, radio = "street",
        },
        {
            key = "depot", sign = "Bus depot", phase = "level",
            goal = { "Reach the bus depot", "Through the hospital, out by the ambulance bay" },
            target = { x = 83.5, y = 14 }, reach = { 36, 12.3, 110, 62 }, next = "generator",
        },
        {
            key = "generator",
            sign = "Start the generator",
            phase = "level",
            goal = { "Start the generator", "The gate needs power. The noise will bring all of them" },
            target = GENERATOR,
            marks = { GENERATOR },
            radio = "depot",
            offer = function(m, id, near)
                if near(id, GENERATOR, 2.6) then
                    return {
                        key = "generator", text = "Hold to start the generator", ms = 4000, move = "pump",
                        sound = "starter", go = function() return "run", function() m.go("hold") end end,
                    }
                end
            end,
        },
        {
            key = "hold",
            sign = "Stay here",
            target = GENERATOR,
            phase = "holdout",
            hold = 1,
            until_ = "until the gate opens",
            goal = { "Hold out until the gate opens", "Stay together, stay alive" },
            next = "escape",
            radio = "hold",
            noise = { "generator", 88, 56 },
            begin = function(m)
                m.sounds("horde", 1)
                m.sounds("generator", 0.4, true)
                m.run().smoke = playEffectOnce(
                    FX_SMOKE, m.origin.x + 88, m.origin.y + 56, m.origin.z + 2.4, 600000, m.dimension, 0
                )
                m.horde.wake(m.origin.x + 88, m.origin.y + 56, 90)
            end,
        },
        {
            key = "escape", sign = "Safe house", phase = "escape", finish = true,
            goal = { "Run for the safe house", "Through the gate and down the alleys" },
            target = { x = -62.5, y = 53 }, marks = { { x = -60.15, y = 53, h = 3 } }, open = { gate = true },
            radio = "gate", begin = function(m) m.tell("The gate is open. Run!") end,
        },
    },
}
