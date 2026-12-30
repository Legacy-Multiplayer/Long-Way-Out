-- Searching: crates, bags and cabinets with random contents, a backpack, dropped things, and the notes that tell what
-- happened in Coldwater. The page only shows what the server revealed; every move is checked here.
local js = require("core.text").js
local Loot = { BAG = 8, REVEAL_MS = 650 }

Loot.items = {
    medkit = { name = "Medkit", info = "Heals 80. Gets you up alone.", use = true, tier = 2 },
    pills = { name = "Painkillers", info = "Heals 40, at once.", use = true, tier = 1 },
    bomb = { name = "Pipe bomb", info = "Lures the dead, then goes off.", use = true, tier = 3 },
    ammo = { name = "Ammo", info = "Fills up your weapon.", use = true, tier = 1 },
    watch = { name = "Gold watch", info = "Worth 25 coins at the safe house.", coins = 25, tier = 2 },
    ring = { name = "Wedding ring", info = "Worth 40 coins at the safe house.", coins = 40, tier = 3 },
    cash = { name = "Cash", info = "Worth 10 coins at the safe house.", coins = 10, tier = 1 },
    camera = { name = "Camera", info = "Worth 20 coins at the safe house.", coins = 20, tier = 2 },
    gold = { name = "Gold bar", info = "Worth 100 coins at the safe house.", coins = 100, tier = 4 },
    note = { name = "Note", info = "Someone wrote this.", tier = 2 },
}
-- side: a sidearm, kept next to the main gun, with endless ammo
Loot.guns = {
    pistol = { name = "Pistol", ammo = 9999, clip = 17, side = true },
    silenced = { name = "Silenced pistol", ammo = 9999, clip = 17, side = true, info = "wakes nobody" },
    deagle = { name = "Desert Eagle", ammo = 9999, clip = 7, side = true },
    shotgun = { name = "Shotgun", ammo = 72, clip = 1 },
    sawnoff = { name = "Sawn-off", ammo = 80, clip = 2 },
    combat = { name = "Combat shotgun", ammo = 90, clip = 7 },
    uzi = { name = "Micro SMG", ammo = 500, clip = 50 },
    tec9 = { name = "Tec-9", ammo = 500, clip = 50 },
    smg = { name = "SMG", ammo = 420, clip = 30 },
    ak = { name = "AK-47", ammo = 330, clip = 30 },
    rifle = { name = "M4", ammo = 360, clip = 50 },
    country = { name = "Country rifle", ammo = 70, clip = 1 },
    sniper = { name = "Sniper rifle", ammo = 50, clip = 1 },
}
Loot.quality = { { name = "Worn", power = 1.0 }, { name = "Clean", power = 1.3 }, { name = "Military", power = 1.7 } }
Loot.notes = {
    coldwater = {
        {
            "Shopping list, back side",
            "Milk, bread, batteries. Mum, if you come back here: I waited two days. I took the bike. I am going to Grandpa's. Please be angry with me later.",
        },
        {
            "Mill Street, day 2",
            "They told us to stay inside. Then they stopped telling us anything. The baker is in the street. He still wears the apron.",
        },
        {
            "Army field card",
            "Ash Avenue checkpoint. Orders: nobody passes. 21:40, orders: let the children pass. 22:15, no more orders. Cpl. Dane",
        },
        {
            "Ward 3, night shift",
            "Patient 14 asked for water eleven times. Patient 14 died at 02:10. Patient 14 asked for water at 02:26. E. Reyes, RN",
        },
        {
            "Elena, to her sister",
            "If the radio works, stop looking for me. You would come here, and I can't let you see this place. Keep talking to people. You were always good at that.",
        },
        {
            "Morgue log",
            "Drawers full at 04:00. Drawers empty at 05:30. I am locking this door from the outside and I am not sorry.",
        },
        {
            "Depot foreman",
            "Generator still runs. We used it once to get the gate up. It took nine of us to start it and four of us made it through.",
        },
        {
            "On a bus seat",
            "Line 7, last stop. Driver said wait, he only wants to look. That was yesterday. It is a nice bus. We are still waiting.",
        },
    },
    harrow = {
        { "Pinned to a dryer", "Machine 6 eats coins. Machine 2 has my husband in it. Do not open machine 2." },
        {
            "Hollis Arms, last receipt",
            "One rifle, no charge. Kid was maybe sixteen. Told him to aim for the head and not to look at the faces. He said he knew most of the faces.",
        },
        {
            "Conductor's notebook",
            "17:52 stopped in the tunnel, signal red. 18:20 still red. 19:05 passengers say something is walking along the roof.",
        },
        {
            "Signal box log",
            "I set every light to red. Nothing leaves Harrow, nothing comes in. If someone reads this: I could see them on the train from up here. I still did it. T. Marsh",
        },
        {
            "Father Corwin",
            "The bell calls them. We learned that on Sunday. So I tied the door to it, and when I am gone, whoever wants in will at least know what is coming.",
        },
        {
            "Cottage 4, kitchen table",
            "Took the boat with the Hales. Four seats, five of us. Dad said he would follow. He filled our tank first.",
        },
        { "Fish market chalkboard", "TODAY: nothing. TOMORROW: nothing. Ice still good. Do not go in the ice room." },
        {
            "Bridge keeper",
            "She lifts with the engine or not at all. Fill her up, pull the choke and pray. She takes her time coming down and she wakes the whole harbour doing it.",
        },
    },
}

-- model, height of its centre above the floor, scale, title, what it is made of
local BOXES = {
    { 1220, 0.34, "Cardboard box" }, { 1221, 0.46, "Moving box" }, { 1230, 0.40, "Cardboard box" },
    { 1271, 0.34, "Wooden crate" }, { 2919, 0.34, "Travel bag", 0.5 }, { 1264, 0.46, "Rubbish bag" },
    { 964, 0.0, "Metal crate" }, { 1550, 0.39, "Backpack" },
}
local COMMON = {
    { "ammo", 24 }, { "pills", 17 }, { "medkit", 9 }, { "bomb", 9 }, { "cash", 17 }, { "watch", 8 }, { "camera", 7 },
    { "ring", 5 }, { "gold", 2 }, { "gun", 12 },
}
-- the first EARLY ones turn up from the start, the rest further in
local GUNS, EARLY = {
    "shotgun", "smg", "rifle", "sawnoff", "uzi", "tec9", "silenced", "ak", "combat", "sniper", "country", "deagle",
}, 7

local function pick(list)
    local sum = 0
    for _, e in ipairs(list) do
        sum = sum + e[2]
    end
    local n = math.random() * sum
    for _, e in ipairs(list) do
        n = n - e[2]
        if n <= 0 then return e[1] end
    end
    return list[1][1]
end

--- ctx: players, dimension, origin, page(id,code), toast(id,text), sound(id,name,vol), world(name,x,y,range,vol),
--- moves, focus(id,on), use(id,key) -> bool, takeGun(id,gun) -> old gun, earn(id,coins)
function Loot.create(ctx)
    local self = { boxes = {} }
    local boxes, players, O = self.boxes, ctx.players, ctx.origin
    local serial = 0

    -- `id`: whose skin the picture shows, for guns already in their hands
    local function describe(item, id)
        if not item then return "null" end
        if item.gun then
            local g, q = Loot.guns[item.gun], Loot.quality[item.q]
            return string.format(
                '{"k":"gun","img":"%s","name":%s,"info":"%s, +%d%% damage%s","tier":%d}',
                id and ctx.look(id, item.gun) or "w_" .. item.gun, js(g.name), q.name,
                math.floor(q.power * 100 - 99.5), g.info and ", " .. g.info or "", item.q + 1
            )
        end
        local i = Loot.items[item.key]
        return string.format(
            '{"k":"%s","name":%s,"info":%s,"tier":%d,"use":%s}', item.key, js(i.name), js(i.info), i.tier,
            tostring(i.use == true)
        )
    end

    local function add(x, y, title, items, model, up, scale, turn)
        serial = serial + 1
        local b = { id = serial, x = x, y = y, title = title, items = items, seen = 0 }
        if model then
            b.object = createWorldObject(
                model, O.x + x, O.y + y, O.z + (ctx.floor(x, y)) + up, 0, 0, turn or math.random(0, 359), 90,
                ctx.dimension
            )
            if scale then
                setWorldObjectScale(b.object, scale)
            end
        end
        b.label = createWorldLabel(
            "Search", 0xC6D46AFF, O.x + x, O.y + y, O.z + ctx.floor(x, y) + 1.05, 7, ctx.dimension, true
        ) -- the server takes the dimension before testLOS
        boxes[serial] = b
        return b
    end

    local function remove(b)
        if b.object and isWorldObjectValid(b.object) then
            removeWorldObject(b.object)
        end
        if b.label and b.label >= 0 then
            removeWorldLabel(b.label)
        end
        boxes[b.id] = nil
    end

    function self.clear()
        for id in pairs(players) do
            self.close(id)
        end
        for _, b in pairs(boxes) do
            remove(b)
        end
    end

    --- Fills the town. places are sorted from the start to the end; later ones hold better guns. crates always stand
    --- where they are: { x, y, title, "gun shotgun 2, medkit, note 1", model, height, scale, turn }.
    function self.lay(places, crates)
        self.clear()
        local gun = function(k, q) return { gun = k, q = q or 1 } end
        for _, c in ipairs(crates) do
            local items = {}
            for what in c[4]:gmatch("[^,]+") do
                -- "gun shotgun 2" is a gun and its quality, "note 1" a note and its number, "medkit" just a thing
                local ok, kind, detail, quality = sscanf(what, "wW()I(1)")
                assert(ok, "crate '" .. c[3] .. "': " .. tostring(kind))
                items[#items + 1] = kind == "gun" and gun(detail, quality) or { key = kind, note = tonumber(detail) }
            end
            add(c[1], c[2], c[3], items, c[5] or 2977, c[6] or -0.12, c[7], c[8])
        end
        local want, left = 46, #places
        local spots = {}
        for i, p in ipairs(places) do
            if math.random() < want / left then
                spots[#spots + 1] = { x = p.x, y = p.y, far = i / #places }
                want = want - 1
            end
            left = left - 1
        end
        for i, p in ipairs(spots) do
            local items = {}
            for n = 1, math.random(1, 3) + (math.random() < 0.25 and 1 or 0) do
                local key = pick(COMMON)
                if key == "gun" then
                    local r = math.random() + p.far * 0.45
                    items[n] = gun(
                        GUNS[math.random(p.far < 0.3 and EARLY or #GUNS)], r > 1.1 and 3 or r > 0.6 and 2 or 1
                    )
                else
                    items[n] = { key = key }
                end
            end
            local note = 1 + math.floor((i - 1) / #spots * 7) + 1
            if (i - 1) % math.max(1, math.floor(#spots / 7)) == 2 and note <= #ctx.notes then
                items[#items + 1] = { key = "note", note = note }
            end
            local b = BOXES[math.random(#BOXES)]
            add(p.x, p.y, b[3], items, b[1], b[2], b[4])
        end
    end

    --- The closest box in reach; `useful` skips emptied ones. Also returns the squared distance.
    function self.near(id, useful)
        local x, y = ctx.spot(id)
        if not x then return end
        local best, bestD
        for _, b in pairs(boxes) do
            local d = (b.x - x)^2 + (b.y - y)^2
            if d < 2.1^2 and (not bestD or d < bestD) and not (useful and b.spent) then
                best, bestD = b, d
            end
        end
        return best, bestD
    end

    local function show(id)
        local s = players[id]
        if not s or not s.panel then return end
        local b, parts, bag = s.panel.box, {}, {}
        if b then
            for i = 1, #b.items do
                parts[i] = i > b.seen and '"?"' or b.items[i] and describe(b.items[i]) or "null"
            end
        end
        for i = 1, Loot.BAG do
            bag[i] = describe(s.bag[i])
        end
        ctx.page(
            id,
            string.format(
                "loot({title:%s,slots:[%s],bag:[%s],guns:[%s,%s]})", js(b and b.title or ""), table.concat(parts, ","),
                table.concat(bag, ","), describe(s.side, id), describe(s.gun, id)
            )
        )
    end

    local function showBox(b)
        for id, s in pairs(players) do
            if s.panel and s.panel.box == b then
                show(id)
            end
        end
    end

    local function empty(b)
        for i = 1, #b.items do
            if b.items[i] then return false end
        end
        return true
    end

    function self.open(id, b)
        local s = players[id]
        if s.panel then return end
        s.panel = { box = b, at = getSystemTickCount() }
        if b then
            ctx.moves.play(id, "search")
            if b.seen < #b.items then
                ctx.sound(id, "search", 0.7, true)
            end
        end
        ctx.focus(id, true)
        show(id)
    end

    function self.close(id, quiet)
        local s = players[id]
        if not s or not s.panel then return end
        local b = s.panel.box
        s.panel = nil
        ctx.stopSound(id, "search")
        ctx.focus(id, false)
        ctx.page(id, "lootClose()")
        if b and quiet then
            ctx.moves.stop(id)
        elseif b then
            ctx.moves.play(id, "searchUp")
        end
        if b and boxes[b.id] then
            local done = b.seen >= #b.items and empty(b)
            b.spent = done
            if done and b.dropped then
                remove(b)
            elseif done then
                updateWorldLabel(b.label, 0x77756DFF, "Empty")
            end
        end
    end

    --- Reveals one more thing for everyone who is searching.
    function self.tick(now)
        for id, s in pairs(players) do
            local b = s.panel and s.panel.box
            if b and b.seen < #b.items and now - (b.at or s.panel.at) >= Loot.REVEAL_MS then
                b.at, b.seen = now, b.seen + 1
                ctx.sound(id, "reveal", 0.6)
                if b.seen >= #b.items then
                    ctx.stopSound(id, "search")
                end
                showBox(b)
            end
        end
    end

    local function slotFor(s)
        for i = 1, Loot.BAG do
            if not s.bag[i] then return i end
        end
    end

    --- Straight into the backpack; false when it is full.
    function self.give(id, key)
        local s = players[id]
        local slot = slotFor(s)
        if not slot then return false end
        s.bag[slot] = { key = key }
        show(id)
        return true
    end

    --- A new box with things already in view.
    function self.crate(x, y, title, items) add(x, y, title, items, 2977, -0.12).seen = #items end

    function self.take(id, i)
        local s = players[id]
        local b = s and s.panel and s.panel.box
        local item = b and math.type(i) == "integer" and i >= 1 and i <= b.seen and b.items[i]
        if not item then return end
        if item.gun then
            ctx.sound(id, "gunpick", 0.8)
            b.items[i] = ctx.takeGun(id, item) or false
        elseif item.key == "note" then
            b.items[i] = false
            ctx.sound(id, "take", 0.7)
            if not s.notes[item.note] then
                s.notes[item.note] = true
                s.noteCount = (s.noteCount or 0) + 1
                ctx.earn(id, 5)
            end
            local n = ctx.notes[item.note]
            ctx.page(id, string.format("note(%s,%s,%d,%d)", js(n[1]), js(n[2]), s.noteCount, #ctx.notes))
        else
            if item.key == "ammo" and ctx.use(id, "ammo") then
                b.items[i] = false
            else
                local slot = slotFor(s)
                if not slot then
                    ctx.sound(id, "deny", 0.6)
                    return ctx.toast(id, "Your backpack is full.")
                end
                s.bag[slot], b.items[i] = item, false
            end
            ctx.sound(id, "take", 0.7)
        end
        ctx.moves.chain(id, "grab", 450, "search")
        showBox(b)
    end

    --- From the backpack to the open box, or to the floor.
    function self.drop(id, i)
        local s = players[id]
        local item = s and math.type(i) == "integer" and s.bag[i]
        if not item or s.status ~= "up" then return end
        s.bag[i] = nil
        ctx.sound(id, "drop", 0.8)
        local b = s.panel and s.panel.box
        if b then
            local free
            for n = 1, #b.items do
                if not b.items[n] then
                    free = n
                    break
                end
            end
            free = free or #b.items + 1
            b.items[free] = item
            b.seen = math.max(b.seen, free)
            ctx.moves.chain(id, "grab", 450, "search")
            return showBox(b)
        end
        ctx.moves.play(id, "drop")
        local x, y = ctx.spot(id)
        local near = self.near(id)
        if near and near.dropped then
            near.items[#near.items + 1] = item
            near.seen = #near.items
        else
            local d = add(x, y, "Dropped things", { item }, 2919, 0.2, 0.3)
            d.dropped, d.seen = true, 1
        end
        show(id)
    end

    function self.useSlot(id, i)
        local s = players[id]
        local item = s and math.type(i) == "integer" and s.bag[i]
        if not item or not Loot.items[item.key].use then return end
        self.close(id, true)
        ctx.use(id, item.key)
    end

    function self.count(id, key)
        local n = 0
        for i = 1, Loot.BAG do
            local e = players[id].bag[i]
            if e and e.key == key then
                n = n + 1
            end
        end
        return n
    end

    function self.spend(id, key)
        for i = 1, Loot.BAG do
            local e = players[id].bag[i]
            if e and e.key == key then
                players[id].bag[i] = nil
                return true
            end
        end
        return false
    end

    --- Coins for the valuables carried out.
    function self.cashIn(id)
        local sum, s = 0, players[id]
        for i = 1, Loot.BAG do
            local e = s.bag[i]
            local c = e and Loot.items[e.key].coins
            if c then
                sum = sum + c
                s.bag[i] = nil
            end
        end
        return sum
    end

    self.show = show
    return self
end

return Loot
