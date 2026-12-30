-- The horde's walking grid, loaded from the map's data file (built offline from its collision boxes).
-- `flow` gives every cell its walking distance to the nearest goal; one field steers the whole horde around walls.
-- Doors can shut cells: a closed gate is simply not walkable until it opens.
local Nav = {}
local AROUND = {
    { 1, 0, 10 }, { 0, 1, 10 }, { -1, 0, 10 }, { 0, -1, 10 }, { 1, 1, 14 }, { -1, 1, 14 }, { -1, -1, 14 },
    { 1, -1, 14 },
}

--- Every call returns its own grid: the cells and links are shared, what is shut is not.
function Nav.load(map)
    local g, o = map.grid, map.origin
    local W, H, X0, Y0 = g.width, g.height, o.x + g.x, o.y + g.y
    local built = map.built or { nodes = {}, links = {}, cells = {} }
    local nodes, links, shut = built.nodes, built.links, {}
    local self = { nodes = nodes, links = links, shut = shut, cells = built.cells, version = 0 }

    local function key(col, row)
        if col >= 1 and row >= 1 and col <= W and row <= H then return (row - 1) * W + col end
    end

    if not map.built then
        for row = 1, H do
            for col = 1, W do
                local c = g.rows[row]:sub(col, col)
                if c ~= "#" then
                    local k = (row - 1) * W + col
                    nodes[k] = {
                        x = X0 + col - 0.5, y = Y0 + row - 0.5, z = o.z + (c == ":" and g.pavement or 0), col = col,
                        row = row,
                    }
                    self.cells[#self.cells + 1] = k
                end
            end
        end
        local cut = {}
        for _, c in ipairs(g.cuts) do
            local a, b = key(c[1], c[2]), key(c[1] + c[3], c[2] + 1)
            cut[a .. ":" .. b], cut[b .. ":" .. a] = true, true
        end
        for k, n in pairs(nodes) do
            local list = {}
            for _, d in ipairs(AROUND) do
                local other = key(n.col + d[1], n.row + d[2])
                if other
                    and nodes[other]
                    and (
                        d[3] == 10
                            or (
                                nodes[key(n.col + d[1], n.row)]
                                    and nodes[key(n.col, n.row + d[2])]
                                    and not cut[k .. ":" .. other]
                            )
                    ) then
                    list[#list + 1] = { other, d[3] }
                end
            end
            links[k] = list
        end
        map.built = built
    end

    --- The cell under (or right next to) a position; closed cells do not count.
    function self.at(x, y)
        local col, row = math.floor(x - X0) + 1, math.floor(y - Y0) + 1
        for ring = 0, 2 do
            local best, bestD
            for dx = -ring, ring do
                for dy = -ring, ring do
                    if math.max(math.abs(dx), math.abs(dy)) == ring then
                        local k = key(col + dx, row + dy)
                        local n = k and nodes[k]
                        if n and not shut[k] then
                            local d = (n.x - x)^2 + (n.y - y)^2
                            if not bestD or d < bestD then
                                best, bestD = k, d
                            end
                        end
                    end
                end
            end
            if best then return best end
        end
    end

    --- True when a body can walk the straight line between two points.
    function self.clear(ax, ay, bx, by)
        local steps = math.max(1, math.ceil(math.sqrt((bx - ax)^2 + (by - ay)^2) / 0.15))
        for i = 1, steps do
            local k = key(
                math.floor(ax + (bx - ax) * i / steps - X0) + 1, math.floor(ay + (by - ay) * i / steps - Y0) + 1
            )
            if not k or not nodes[k] or shut[k] then return false end
        end
        return true
    end

    --- Opens or closes every cell inside a box (local map coordinates).
    function self.setShut(x0, y0, x1, y1, closed)
        for k, n in pairs(nodes) do
            local x, y = n.x - o.x, n.y - o.y
            if x >= x0 and x <= x1 and y >= y0 and y <= y1 then
                shut[k] = closed or nil
            end
        end
        self.version = self.version + 1
    end

    --- Walking distance (tenths of a metre) from every reachable cell to the nearest goal cell.
    function self.flow(goals)
        local field, buckets, level, last = {}, {}, 0, 0
        buckets[0] = {}
        for _, k in ipairs(goals) do
            field[k] = 0
            table.insert(buckets[0], k)
        end
        while level <= last do
            local list = buckets[level]
            if list then
                for i = 1, #list do
                    local k = list[i]
                    if field[k] == level then
                        for _, l in ipairs(links[k]) do
                            local other, cost = l[1], level + l[2]
                            local old = field[other]
                            if (not old or cost < old) and not shut[other] then
                                field[other] = cost
                                local b = buckets[cost]
                                if b then
                                    b[#b + 1] = other
                                else
                                    buckets[cost] = { other }
                                end
                                if cost > last then
                                    last = cost
                                end
                            end
                        end
                    end
                end
                buckets[level] = nil
            end
            level = level + 1
        end
        return field
    end

    --- Where the way down the field leads after so many cells, and the walking distance in metres.
    function self.toward(field, k, steps)
        if not field[k] then return end
        local metres = field[k] / 10
        for _ = 1, steps do
            local best, bestD = nil, field[k]
            for _, l in ipairs(links[k]) do
                local d = field[l[1]]
                if d and d < bestD then
                    best, bestD = l[1], d
                end
            end
            if not best then break end
            k = best
        end
        return nodes[k], metres
    end

    --- Cells leading down the field. `busy` counts cells other zombies head through, so a horde spreads out.
    function self.descend(field, k, steps, busy)
        local out = {}
        for _ = 1, steps do
            local here = field[k]
            if not here or here == 0 then break end
            local best, bestCost
            for _, l in ipairs(links[k]) do
                local d = field[l[1]]
                if d and d < here then
                    local cost = d + l[2] + (busy[l[1]] or 0) * 6 + math.random(0, 3)
                    if not bestCost or cost < bestCost then
                        best, bestCost = l[1], cost
                    end
                end
            end
            if not best then break end
            busy[best] = (busy[best] or 0) + 1
            k = best
            out[#out + 1] = k
        end
        return out
    end

    return self
end

return Nav
