-- Paces the level: quiet streets with wanderers ahead, then a horde, then room to breathe. How long the quiet lasts
-- depends on how the team is doing. The generator and the last run have their own rhythm.
local Director = {}

Director.LEVELS = {
    normal = {
        name = "Normal", damage = 1.0, wander = 20, horde = 22, gap = { 45, 70 }, special = { 26, 42 }, cap = 55,
        hold = 75, pay = 1,
    },
    hard = {
        name = "Hard", damage = 1.4, wander = 28, horde = 30, gap = { 35, 55 }, special = { 18, 30 }, cap = 70,
        hold = 90, pay = 1.5,
    },
    nightmare = {
        name = "Nightmare", damage = 2.0, wander = 34, horde = 40, gap = { 26, 42 }, special = { 11, 20 }, cap = 80,
        hold = 110, pay = 2.5,
    },
}

--- toEnd: walking distance of every cell to the finish. say(event) tells the game when a horde comes.
function Director.create(horde, toEnd, say)
    local self = { level = Director.LEVELS.normal, phase = "off" }
    local nextHorde, nextWander, nextRush, nextSpecial, bruteAt = 0, 0, 0, 0, nil
    local BAG = { "stalker", "screamer", "bloater", "stalker", "bloater", "screamer" }
    local turn = 0

    local function gap(now, health)
        local g = self.level.gap
        -- a hurt team gets a longer rest, a healthy one a shorter
        nextHorde = now + math.random(g[1], g[2]) * 1000 * (health < 40 and 1.4 or health > 80 and 0.85 or 1)
    end

    function self.start(level, now)
        self.level, self.phase = level, "level"
        horde.damage, horde.cap = level.damage, level.cap
        gap(now, 60)
        nextSpecial, bruteAt = now + 15000, nil
    end

    --- seconds: how long a hold-out lasts; the brute comes half way.
    function self.set(phase, now, seconds)
        self.phase, nextRush, bruteAt = phase, now + 2500, nil
        if phase == "holdout" then
            bruteAt = now + (seconds or self.level.hold) * 500
        end
    end

    --- people: survivors on their feet with .cell and .health
    function self.tick(now, people)
        if self.phase == "off" or #people == 0 then return end
        local lead, health = math.huge, 0
        for _, p in ipairs(people) do
            health = health + p.health / #people
            if p.cell and toEnd[p.cell] then
                lead = math.min(lead, toEnd[p.cell])
            end
        end
        if now >= nextWander then
            nextWander = now + 900
            if horde.alive < self.level.wander then
                -- mostly ahead of the team, never far behind it
                local n = horde.place(20, 62, function(k) return toEnd[k] and toEnd[k] < lead + 120 end)
                if n then
                    horde.wander(n)
                end
            end
            horde.prune(95)
        end
        if now >= nextSpecial then
            local g = self.level.special
            nextSpecial = now + math.random(g[1], g[2]) * 1000
            turn = turn + 1
            -- in the late game every sixth one is a brute
            local kind = turn % 6 == 0 and "brute" or BAG[math.random(#BAG)]
            if horde.special(kind, 24, 58, kind == "screamer") then
                say(kind)
            end
        end
        if bruteAt and now >= bruteAt then
            bruteAt = nil
            horde.special("brute", 18, 60)
            say("half")
        end
        if self.phase == "level" and now >= nextHorde then
            horde.rush(self.level.horde)
            say("horde")
            gap(now + 15000, health)
        elseif self.phase == "holdout" and now >= nextRush then
            nextRush = now + 11000
            horde.rush(math.ceil(self.level.horde * 0.6), 18, 60)
        elseif self.phase == "escape" and now >= nextRush then
            nextRush = now + 19000
            horde.rush(math.ceil(self.level.horde * 0.5), 18, 55)
        end
    end

    return self
end

return Director
