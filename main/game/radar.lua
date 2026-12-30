-- The way to go, on GTA's own radar: the map's floor plan and a green line to the objective are radar zones, the
-- objective is a map icon, teammates are GTA's player markers. The game draws all of it itself, every frame and turned
-- with the camera, so nothing lags behind; the server only sends a change when the way changes.
-- The same way lies on the ground as arrows, for the next stretch in front of everyone.
local Radar = {}
local BACK, FLOOR, WAY = 0x0B0D0AFF, 0x6E7468FF, 0xB8F03CFF
local MARGIN, SMALL, LEAST = 420, 120, 8 -- metres of dark around the map, props to leave out (cells), smallest patch
local STEP, LONGEST = 40, 45 -- a piece of the line every 4 m (tenths of a metre), at most this many
local ARROW, ARROWS = 80, 4 -- an arrow on the ground every 8 m, the next four
local ICON, ICONS, FIRST = 41, 8, 0 -- GTA's red target

--- The walkable cells as few rectangles: { x0, y0, x1, y1 } in cells. Cars and crates are left out.
function Radar.plan(grid)
    local W, H, open, seen, out = grid.width, grid.height, {}, {}, {}
    for r = 1, H do
        for c = 1, W do
            open[(r - 1) * W + c] = grid.rows[r]:sub(c, c) ~= "#"
        end
    end
    for k = 1, W * H do
        if not open[k] and not seen[k] then
            local list, i = { k }, 1
            seen[k] = true
            while list[i] do
                local at = list[i]
                local col = (at - 1) % W
                for _, n in ipairs({ col > 0 and at - 1 or 0, col < W - 1 and at + 1 or 0, at - W, at + W }) do
                    if n >= 1 and n <= W * H and not open[n] and not seen[n] then
                        seen[n] = true
                        list[#list + 1] = n
                    end
                end
                i = i + 1
            end
            if #list <= SMALL then
                for _, n in ipairs(list) do
                    open[n] = true
                end
            end
        end
    end
    for r = 0, H - 1 do
        for c = 0, W - 1 do
            if open[r * W + c + 1] then
                local c1, r1 = c, r + 1
                while c1 < W and open[r * W + c1 + 1] do
                    c1 = c1 + 1
                end
                while r1 < H do
                    local whole = true
                    for i = c, c1 - 1 do
                        if not open[r1 * W + i + 1] then
                            whole = false
                            break
                        end
                    end
                    if not whole then break end
                    r1 = r1 + 1
                end
                for y = r, r1 - 1 do
                    for x = c, c1 - 1 do
                        open[y * W + x + 1] = false
                    end
                end
                if (c1 - c) * (r1 - r) >= LEAST then
                    out[#out + 1] = { c, r, c1, r1 }
                end
            end
        end
    end
    return out
end

--- Makes the floor plans, once at the start: zones are drawn in the order they were made, so the line comes on top.
function Radar.setup(maps)
    for _, key in ipairs(maps.order) do
        local data = maps[key].data
        local g, o, zones = data.grid, data.origin, {}
        local x, y = o.x + g.x, o.y + g.y
        zones[1] = { createRadarZone(x - MARGIN, y - MARGIN, x + g.width + MARGIN, y + g.height + MARGIN), BACK }
        for _, r in ipairs(Radar.plan(g)) do
            zones[#zones + 1] = { createRadarZone(x + r[1], y + r[2], x + r[3], y + r[4]), FLOOR }
        end
        for _, z in ipairs(zones) do
            assert(z[1] >= 0, "no radar zone left for " .. key)
        end
        data.zones = zones
    end
end

--- ctx: nav, data, dimension, origin.
function Radar.create(ctx)
    local nav, O = ctx.nav, ctx.origin
    local line, arrows, viewers = {}, {}, {}
    local self = {}

    --- Cells on the way down the field, one wherever it passes a multiple of the step. They belong to the way and not
    --- to the walker, so walking along only takes pieces off the near end.
    local function trace(field, k)
        local out = {}
        while k and field[k] and field[k] > 0 and #out < LONGEST do
            local here, best, bestD = field[k], nil, field[k]
            for _, l in ipairs(nav.links[k]) do
                local d = field[l[1]]
                if d and d < bestD then
                    best, bestD = l[1], d
                end
            end
            if not best then break end
            if here // STEP ~= bestD // STEP then
                out[#out + 1] = { k = k, d = here // STEP * STEP, to = best }
            end
            k = best
        end
        return out
    end

    local function hide(id, k)
        local z = line[k]
        if not z then return end
        z.seen[id] = nil
        if not next(z.seen) then
            removeRadarZone(z.id)
            line[k] = nil
        else
            hideRadarZoneForPlayer(id, z.id)
        end
    end

    function self.show(id)
        if viewers[id] then return end
        viewers[id] = { way = {}, icons = {}, arrows = {} }
        for _, z in ipairs(ctx.data.zones) do
            showRadarZoneForPlayer(id, z[1], z[2])
        end
    end

    --- The line from cell k down the field; no field: no line.
    function self.way(id, field, k)
        local v = viewers[id]
        if not v then return end
        local want, near = {}, {}
        if field then
            for _, p in ipairs(trace(field, k)) do
                want[p.k] = true
                if p.d % ARROW == 0 and #near < ARROWS then
                    near[#near + 1] = p
                end
            end
        end
        for c in pairs(v.way) do
            if not want[c] then
                hide(id, c)
                v.way[c] = nil
            end
        end
        for c in pairs(want) do
            if not v.way[c] then
                local z = line[c]
                if not z then
                    local n = nav.nodes[c]
                    local zone = createRadarZone(n.x - 2, n.y - 2, n.x + 2, n.y + 2)
                    if zone >= 0 then
                        z = { id = zone, seen = {} }
                        line[c] = z
                    end
                end
                if z then
                    z.seen[id], v.way[c] = true, true
                    showRadarZoneForPlayer(id, z.id, WAY)
                end
            end
        end
        v.arrows = near
    end

    --- The places to go to, { { x, y } } in world coordinates.
    function self.icons(id, list)
        local v = viewers[id]
        if not v then return end
        for i = 1, ICONS do
            local p = list[i]
            local name = p and string.format("%.0f,%.0f", p.x, p.y)
            if v.icons[i] ~= name then
                if v.icons[i] then
                    removePlayerMapIcon(id, FIRST + i - 1)
                end
                if p then
                    createPlayerMapIcon(id, FIRST + i - 1, p.x, p.y, O.z + 1, ICON, 0, 1)
                end
                v.icons[i] = name
            end
        end
    end

    --- Lays the arrows everybody needs and takes away what lies behind the team.
    function self.ground()
        local want = {}
        for _, v in pairs(viewers) do
            for _, p in ipairs(v.arrows) do
                want[p.k] = p
            end
        end
        for k, a in pairs(arrows) do
            if not want[k] or want[k].to ~= a.to then
                if isWorldObjectValid(a.object) then
                    removeWorldObject(a.object)
                end
                arrows[k] = nil
            end
        end
        for k, p in pairs(want) do
            if not arrows[k] then
                local n, ahead = nav.nodes[k], nav.nodes[p.to]
                -- the model points down: tipped over it points the way it faces
                local o = createWorldObject(
                    1318, n.x, n.y, n.z + 0.3, 90, 0, math.deg(math.atan(-(ahead.x - n.x), ahead.y - n.y)) % 360, 60,
                    ctx.dimension
                )
                if isWorldObjectValid(o) then
                    setWorldObjectScale(o, 0.8)
                    arrows[k] = { object = o, to = p.to }
                end
            end
        end
    end

    --- `gone`: the player has disconnected, there is nothing left to hide.
    function self.leave(id, gone)
        local v = viewers[id]
        if not v then return end
        for c in pairs(v.way) do
            if gone then
                line[c].seen[id] = nil
                if not next(line[c].seen) then
                    removeRadarZone(line[c].id)
                    line[c] = nil
                end
            else
                hide(id, c)
            end
        end
        if not gone then
            self.icons(id, {})
            for _, z in ipairs(ctx.data.zones) do
                hideRadarZoneForPlayer(id, z[1])
            end
        end
        viewers[id] = nil
    end

    function self.clear()
        for id in pairs(viewers) do
            viewers[id].arrows = {}
        end
        self.ground()
        for k, z in pairs(line) do
            removeRadarZone(z.id)
            line[k] = nil
        end
    end

    return self
end

return Radar
