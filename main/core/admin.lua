-- Admin powers and the F2 panel. The head admin is whoever is logged in to the account named in config.lua (the
-- password proves it, a name alone never does); only they choose the other admins, and nobody else can act on them. The
-- page only asks: every request is checked again here. Bans, admins and the log live in the accounts database.
local Config = require("config")
local Text = require("core.text")
local Catalog = require("shop.catalog")
local Loot = require("game.loot")
local Horde = require("game.horde")
local Director = require("game.director")
-- the name from the unchanged config is nobody's: else the first to register it would be the head admin
local Admin = { OWNER = Config.owner ~= "Replace_This" and Config.owner or "" }
local VIEW = 3
local FLY_MS = 50
local SPEED = { slow = 0.12, normal = 0.38, fast = 1.1 } -- GTA velocity, 50 of these are a metre per second

local LIGHTS = {
    night = { hour = 0, weather = 9 },
    dusk = {
        hour = 20,
        weather = 9,
        look = {
            sceneBrightness = 1, ambientBrightness = 0.9, entityAmbientBrightness = 1.1, directionalBrightness = 0.4,
            ambientColor = 0x8A7668FF, skyColor = 0x2A1E22FF, farClip = 400, fogStart = 90,
        },
    },
    day = {
        hour = 12,
        weather = 1,
        look = {
            sceneBrightness = 1, ambientBrightness = 1.6, entityAmbientBrightness = 1.6, directionalBrightness = 1,
            ambientColor = 0xC8CCD0FF, skyColor = 0x8FA9C0FF, farClip = 600, fogStart = 200,
        },
    },
}

--- Text someone typed: valid UTF-8, no control characters, cut to a length.
local js, clean = Text.js, Text.line
local function whole(v, lo, hi)
    return type(v) == "number" and v == v and v >= lo and v <= hi and math.floor(v) or nil
end

--- base: what is the same everywhere. What belongs to one game (its horde, loot, rules) comes from the game at hand,
--- `cur`: the one of the player something is done to, or the admin's own; from the lobby, the oldest one.
function Admin.create(base)
    local cur
    local g = setmetatable({}, {
        __index = function(_, k)
            local v = base[k]
            if v == nil and cur then
                v = cur[k]
            end
            return v
        end,
        __newindex = base,
    })
    local IDLE = { state = "idle" }

    local function gameOf(id)
        local s = g.players[id]
        if s and s.match then return s.match end
        local first
        for d, m in pairs(g.matches) do
            if not first or d < first.dimension then
                first = m
            end
        end
        return first
    end

    local self, players, O, accounts = {}, g.players, g.origin, g.accounts
    local muted, flyTimer = {}, nil
    local log = {}

    local function role(id)
        local s = players[id]
        local a = s and s.account
        if not a then return nil end
        return a.name:lower() == Admin.OWNER:lower() and "head" or a.admin and "admin" or nil
    end

    self.role = role

    local function out(id)
        local s = players[id]
        return s and s.out and s.ready and s.status ~= nil
    end

    local function up(id) return out(id) and players[id].status == "up" and not players[id].spy end
    --- Nothing can hurt or catch them.
    function self.safe(s) return s.god or s.fly or s.landing or s.spy or s.leaving or false end

    local function everyone(text)
        for id in pairs(players) do
            g.toast(id, text)
        end
    end

    local function note(id, text)
        local who = g.nameOf(id)
        table.insert(log, 1, { at = os.time(), who = who, text = text })
        log[61] = nil
        accounts.log(who, text)
        print("[Long Way Out] admin " .. who .. ": " .. text)
    end

    -- The panel
    local function panelJs(id, code)
        if players[id] and players[id].adminOpen then
            executeWebViewJS(id, VIEW, code)
        end
    end

    local function state(id)
        local list = {}
        for other, s in pairs(players) do
            local a = s.account
            local where = not s.entered and "Logging in"
                or not s.out and (s.fitting and "Fitting room" or "Lobby")
                or not s.ready and "Loading"
                or s.spy and "Watching"
                or s.status == "down" and "Down"
                or s.status == "dead" and "Dead"
                or "Alive"
            list[#list + 1] = string.format(
                '{"id":%d,"name":%s,"account":%s,"coins":%d,"kills":%d,"ping":%d,"hp":%d,"where":"%s","in":%s,"role":"%s","god":%s,"fly":%s,"ghost":%s,"muted":%s,"frozen":%s,"warns":%d,"skin":"%s"}',
                other, js(g.nameOf(other)), tostring(a ~= nil), a and a.coins or 0, a and a.kills or 0,
                getPlayerPing(other) or 0, math.max(0, math.ceil(getPlayerHealth(other) or 0)), where,
                tostring(s.out == true and s.ready == true), role(other) or "", tostring(s.god == true),
                tostring(s.fly == true), tostring(s.ghost == true), tostring(muted[g.nameOf(other):lower()] == true),
                tostring(s.frozen == true), s.warns or 0, a and a.skin or Catalog.DEFAULT
            )
        end
        table.sort(list)
        local m, lines = gameOf(id), {}
        local run = m and m.run() or IDLE
        for i, l in ipairs(log) do
            lines[i] = string.format("[%d,%s,%s]", l.at, js(l.who), js(l.text))
        end
        panelJs(
            id,
            string.format(
                'data({"me":%d,"role":"%s","players":[%s],"run":{"state":"%s","level":"%s","alive":%d,"coming":%d,"paused":%s,"light":"%s","checkpoint":%s},"log":[%s]})',
                id, role(id), table.concat(list, ","),
                m and run.step and m.room.name:gsub('[%c<>\\"]', "") .. ": " .. run.step.goal[1] or "No game",
                run.key or "", m and m.horde.alive or 0, m and m.horde.pending or 0, tostring(run.paused == true),
                m and m.light or "night", tostring(run.checkpoint == true), table.concat(lines, ",")
            )
        )
    end

    local function books(id)
        accounts.bans(function(rows)
            local list = {}
            for i, b in ipairs(rows) do
                list[i] = string.format(
                    "[%d,%s,%s,%s,%d,%d]", b.id, js(b.name), js(b.reason), js(b.by_name), b.at, b.until_at
                )
            end
            panelJs(id, "bans([" .. table.concat(list, ",") .. "])")
        end)
        accounts.admins(function(rows)
            local list = {}
            for i, r in ipairs(rows) do
                list[i] = string.format("[%d,%s,%s,%d]", r.account, js(r.name), js(r.by_name), r.at)
            end
            panelJs(id, "admins([" .. table.concat(list, ",") .. "])")
        end)
    end

    function self.close(id)
        local s = players[id]
        if not s or not s.adminOpen then return end
        s.adminOpen = nil
        destroyWebView(id, VIEW)
        g.refocus(id)
    end

    function self.open(id)
        local s = players[id]
        if not s or not s.entered or s.leaving then return end
        if s.adminOpen then return self.close(id) end
        if not role(id) then
            return g.toast(
                id, s.out and "F2 is for admins. F3 takes you back to the lobby." or "Only admins can open that."
            )
        end
        if s.match then
            s.match.loot.close(id, true)
        end
        s.adminOpen = createWebView(id, VIEW, "asset://web/admin.html", 0, 0, 1, 1, true, 30) and true or nil
        if not s.adminOpen then return end
        g.covered(id)
        setWebViewFocus(id, VIEW, true, true, false)
        togglePlayerCursor(id, true)
    end

    --- The page is ready for its lists.
    function self.hello(id)
        local s = players[id]
        if not s or not s.adminOpen or not role(id) then return end
        local guns, items, shop, skins, places = {}, {}, {}, {}, {}
        for _, t in ipairs(Catalog.types) do
            guns[#guns + 1] = string.format("[%s,%s]", js(t.key), js(Loot.guns[t.key].name))
        end
        for _, k in ipairs({ "medkit", "pills", "bomb", "ammo", "watch", "ring", "cash" }) do
            items[#items + 1] = string.format("[%s,%s]", js(k), js(Loot.items[k].name))
        end
        for _, i in ipairs(Catalog.forSale()) do
            shop[#shop + 1] = string.format("[%s,%s]", js(i.key), js(i.name))
        end
        for _, i in ipairs(Catalog.skins) do
            skins[#skins + 1] = string.format("[%d,%s]", i.model, js(i.name))
        end
        for _, i in ipairs(Catalog.zombies) do
            skins[#skins + 1] = string.format("[%d,%s]", i.model, js("Zombie: " .. i.file:gsub("_", " ")))
        end
        local at = gameOf(id)
        for k in pairs(at and at.def.data.places or {}) do
            places[#places + 1] = js(k)
        end
        table.sort(places)
        panelJs(
            id,
            string.format(
                "lists({guns:[%s],items:[%s],shop:[%s],skins:[%s],places:[%s]})", table.concat(guns, ","),
                table.concat(items, ","), table.concat(shop, ","), table.concat(skins, ","), table.concat(places, ",")
            )
        )
        state(id)
        books(id)
    end

    -- Sending people away
    --- Shows why, then disconnects.
    function self.farewell(id, title, text)
        local s = players[id]
        if not s or s.leaving then return end
        s.leaving = true
        self.close(id)
        setPlayerControllable(id, false)
        g.pages(id, string.format("farewell(%s,%s)", js(title), js(text)))
        createTimer(function()
            if players[id] == s then
                kickPlayer(id)
            end
        end, 5000, false)
    end

    local function banText(b)
        return b.reason
            .. (
                b.until_at == 0 and ". This ban has no end."
                    or ". It ends " .. os.date("%d %b %Y, %H:%M", b.until_at) .. "."
            )
    end

    --- Looks for a ban as soon as someone connects; nobody can log in before the answer is there.
    function self.connect(id)
        local s, name = players[id], getPlayerName(id)
        accounts.findBan(name, getPlayerIPAddress(id) or "", function(ban)
            if players[id] ~= s then return end
            s.cleared, s.ban = true, ban
            -- the owner may always try their password
            if ban and name:lower() ~= Admin.OWNER:lower() then
                createTimer(function()
                    if players[id] == s then
                        self.farewell(id, "You are banned", banText(ban))
                    end
                end, 12000, false)
            end
        end)
    end

    --- True when they may go on to log in or play as a guest.
    function self.admit(id, guest)
        local s = players[id]
        if not s.cleared or s.leaving then return false end
        local owner = getPlayerName(id):lower() == Admin.OWNER:lower()
        if s.ban and (guest or not owner) then
            self.farewell(id, "You are banned", banText(s.ban))
            return false
        end
        if guest and owner then
            g.pages(id, 'failed("That name belongs to the server owner. Log in with its password.")')
            return false
        end
        return true
    end

    --- After logging in: is this account an admin?
    function self.entered(id)
        local s = players[id]
        if muted[g.nameOf(id):lower()] then
            setPlayerVoiceTransmitEnabled(id, false)
        end
        if not s.account then return end
        accounts.isAdmin(s.account.id, function(yes)
            if players[id] ~= s or not s.account then return end
            s.account.admin = yes
            if role(id) then
                g.pages(id, "admin(true)")
            end
        end)
    end

    -- Flying
    local function flyStep()
        local any = false
        for id, s in pairs(players) do
            if (s.fly or s.landing) and up(id) then
                any = true
                local x, y, z = getPlayerCoordinates(id)
                if s.fly and x then
                    local keys, ud, lr = getPlayerKeyStates(id)
                    local fx, fy, fz = getPlayerCameraDirection(id)
                    local flat = fx and math.sqrt(fx * fx + fy * fy) or 0
                    if keys and flat > 0.001 then
                        local go, side = ud < 0 and 1 or ud > 0 and -1 or 0, lr > 0 and 1 or lr < 0 and -1 or 0
                        local rise = (keys & KEY_JUMP ~= 0 and 1 or 0) - (keys & KEY_CROUCH ~= 0 and 1 or 0)
                        local vx, vy, vz = fx * go + fy / flat * side, fy * go - fx / flat * side, fz * go + rise
                        local n = math.sqrt(vx * vx + vy * vy + vz * vz)
                        local speed = keys & KEY_SPRINT ~= 0 and SPEED.fast
                            or keys & KEY_WALK ~= 0 and SPEED.slow
                            or SPEED.normal
                        local moving = n > 0.01
                        if moving then
                            vx, vy, vz = vx / n * speed, vy / n * speed, vz / n * speed
                        end
                        -- the last bit holds against gravity between two updates
                        setPlayerVelocity(id, vx, vy, vz + 0.012)
                        local heading = math.deg(math.atan(-fx, fy)) % 360
                        if not s.heading or math.abs((heading - s.heading + 180) % 360 - 180) > 4 then
                            s.heading = heading
                            setPlayerHeading(id, heading)
                        end
                        local pose = moving and "fly" or "hover"
                        if s.pose ~= pose then
                            s.pose = pose
                            g.moves.play(id, pose)
                        end
                    end
                elseif x then
                    -- sinking softly to the ground after switching off in the air
                    local l = s.landing
                    if g.now() > l.till or l.z and g.now() - l.at > 400 and z > l.z - 0.02 then
                        s.landing = nil
                        g.moves.stop(id)
                    else
                        l.z = z
                        setPlayerVelocity(id, 0, 0, -0.16)
                    end
                end
            elseif s.fly or s.landing then
                s.fly, s.landing, s.pose = nil, nil, nil
            end
        end
        if not any and flyTimer then
            removeTimer(flyTimer)
            flyTimer = nil
        end
    end

    local function fly(id, on)
        local s = players[id]
        if on == (s.fly == true) then return end
        if on then
            s.fly, s.landing, s.pose, s.heading = true, nil, nil, nil
            setPlayerVelocity(id, 0, 0, 0.25)
            g.toast(id, "Flying: move where you look, Space up, C down, hold sprint for fast.")
        else
            s.fly, s.pose = nil, nil
            s.landing = { at = g.now(), till = g.now() + 15000 }
        end
        if not flyTimer then
            flyTimer = createTimer(flyStep, FLY_MS, true)
        end
    end

    -- Watching someone
    local function unspy(id)
        local s = players[id]
        if not s or not s.spy then return end
        s.at, s.spy = { p = s.spy.back, slot = 0 }, nil
        setPlayerSpectating(id, false) -- respawns; onPlayerSpawn puts them back
    end

    local function spy(id, target)
        local s = players[id]
        if s.spy then
            s.spy.target = target
        else
            local x, y = g.spot(id)
            fly(id, false)
            s.landing = nil
            s.spy = { target = target, back = { x = x, y = y } }
            clearPlayerWeapons(id)
            setPlayerSpectating(id, true)
        end
        spectatePlayer(id, target, SPECTATE_MODE_FOLLOW)
    end

    -- What admins can do
    -- to one player: act(id, target, s, a, b) returns the log line, or nil and a reason it can't be done
    local P, W = {}, {}

    local function toggle(field, on, off)
        return function(_, target, s)
            s[field] = not s[field] or nil
            return (s[field] and on or off):format(g.nameOf(target))
        end
    end

    local function needs(test, why, fn)
        return function(id, target, s, a, b)
            if not test(target) then return nil, g.nameOf(target) .. " " .. why end
            return fn(id, target, s, a, b)
        end
    end

    local playing = function(fn) return needs(up, "isn't on their feet in the run.", fn) end
    local inRun = function(fn) return needs(out, "isn't in the run.", fn) end

    function P.coins(_, target, s, n)
        n = whole(n, -1000000, 1000000)
        if not n or n == 0 then return nil, "Type an amount." end
        if not s.account then return nil, "Guests have no coins." end
        n = accounts.addCoins(target, n)
        g.refresh(target)
        g.toast(target, n >= 0 and "An admin gave you " .. n .. " coins." or "An admin took " .. -n .. " coins.")
        return (n >= 0 and "gave %d coins to %s" or "took %d coins from %s"):format(math.abs(n), g.nameOf(target))
    end

    function P.unlock(_, target, s, key)
        if not s.account then return nil, "Guests own nothing." end
        local n = 0
        for _, i in ipairs(Catalog.forSale()) do
            if (key == "all" or i.key == key) and accounts.grant(target, i.key) then
                n = n + 1
            end
        end
        if n == 0 then return nil, "They already own that." end
        local item = key ~= "all" and Catalog.get(key)
        local what = item and item.name or "everything in the shop"
        g.refresh(target)
        g.toast(target, "An admin gave you " .. what .. ".")
        return "gave " .. what .. " to " .. g.nameOf(target)
    end

    P.gun = playing(function(_, target, _, kind, quality)
        if type(kind) ~= "string" or not Loot.guns[kind] then return nil, "Choose a gun." end
        quality = whole(quality, 1, #Loot.quality) or 3
        g.takeGun(target, { gun = kind, q = quality })
        g.sound(target, "gunpick", 0.8)
        return ("gave a %s %s to %s"):format(Loot.quality[quality].name:lower(), Loot.guns[kind].name, g.nameOf(target))
    end)
    P.item = inRun(function(_, target, _, key)
        if type(key) ~= "string" or key == "note" or not Loot.items[key] then return nil, "Choose an item." end
        if not g.loot.give(target, key) then return nil, "Their backpack is full." end
        g.sound(target, "take", 0.7)
        return "gave " .. Loot.items[key].name .. " to " .. g.nameOf(target)
    end)
    P.refill = playing(function(_, target)
        g.give(target)
        g.sound(target, "levelup", 0.6)
        return "refilled " .. g.nameOf(target) .. "'s ammo"
    end)
    P.heal = inRun(function(_, target, s)
        if s.status == "dead" then return nil, "Use Revive." end
        if s.status == "down" then
            g.standUp(target, 100)
        else
            setPlayerHealth(target, 100)
        end
        return "healed " .. g.nameOf(target)
    end)
    P.revive = inRun(function(_, target, s)
        if s.status == "down" then
            g.standUp(target, 100)
        elseif s.status == "dead" then
            local where
            for other in pairs(cur.players) do
                if other ~= target and up(other) then
                    local x, y = g.spot(other)
                    if x then
                        where = { x = x, y = y }
                    end
                    break
                end
            end
            g.putAt(target, where or g.startPoint(), 0)
        else
            return nil, "They are not down or dead."
        end
        return "revived " .. g.nameOf(target)
    end)
    P.god = toggle("god", "made %s unhurtable", "ended god mode for %s")
    P.ghost = toggle("ghost", "hid %s from the zombies", "made %s visible to the zombies")
    P.fly = playing(function(_, target, s)
        local on = not s.fly
        fly(target, on)
        return (on and "gave fly to " or "ended fly for ") .. g.nameOf(target)
    end)
    P.freeze = inRun(function(_, target, s)
        s.frozen = not s.frozen or nil
        if s.status == "up" and not s.pinned then
            setPlayerControllable(target, not s.frozen)
        end
        g.toast(target, s.frozen and "An admin froze you." or "You can move again.")
        return (s.frozen and "froze " or "unfroze ") .. g.nameOf(target)
    end)
    P.go = playing(function(id, target)
        if target == id then return nil, "That's you." end
        if not up(id) then return nil, "Join the run first." end
        if players[id].match ~= players[target].match then return nil, "They are in another game." end
        local x, y, z = getPlayerCoordinates(target)
        setPlayerCoordinates(id, x + 0.8, y, z + 0.1)
        return "went to " .. g.nameOf(target)
    end)
    P.bring = playing(function(id, target)
        if target == id then return nil, "That's you." end
        if not up(id) then return nil, "Join the run first." end
        if players[id].match ~= players[target].match then return nil, "They are in another game." end
        local x, y, z = getPlayerCoordinates(id)
        setPlayerCoordinates(target, x + 0.8, y, z + 0.1)
        return "brought " .. g.nameOf(target)
    end)
    P.place = playing(function(_, target, _, name)
        local p = type(name) == "string" and cur.def.data.places[name]
        if not p then return nil, "Choose a place." end
        setPlayerCoordinates(target, O.x + p.x, O.y + p.y, O.z + 1.2)
        return "sent " .. g.nameOf(target) .. " to the " .. name
    end)
    P.spy = function(id, target)
        if players[id].spy and (target == id or players[id].spy.target == target) then
            unspy(id)
            return "stopped watching"
        end
        if target == id then return nil, "That's you." end
        if not up(id) and not players[id].spy then return nil, "Join the run first." end
        if not up(target) then return nil, g.nameOf(target) .. " isn't on their feet in the run." end
        if players[id].match ~= players[target].match then return nil, "They are in another game." end
        spy(id, target)
        return "is watching " .. g.nameOf(target)
    end
    P.slap = playing(function(_, target)
        g.moves.play(target, "knocked")
        setPlayerVelocity(target, (math.random() - 0.5) * 0.4, (math.random() - 0.5) * 0.4, 0.32)
        g.sound(target, "claw1", 0.9)
        return "slapped " .. g.nameOf(target)
    end)
    P.launch = playing(function(_, target)
        players[target].landing = { at = g.now() + 1500, till = g.now() + 15000 }
        setPlayerVelocity(target, 0, 0, 1.3)
        createTimer(function()
            if not flyTimer then
                flyTimer = createTimer(flyStep, FLY_MS, true)
            end
        end, 1500, false)
        g.sound(target, "boom", 0.6)
        return "launched " .. g.nameOf(target)
    end)
    P.explode = playing(function(_, target, s)
        local x, y, z = getPlayerCoordinates(target)
        playEffectOnce(FX_EXPLOSION_LARGE, x, y, z - 0.4, 2500, g.dimension, 0)
        g.soundAt("boom", x, y, 140, 1)
        fly(target, false)
        s.landing = nil
        g.goDown(target)
        return "blew up " .. g.nameOf(target)
    end)
    P.burn = playing(function(_, target)
        local x, y, z = getPlayerCoordinates(target)
        local e = createEffect(FX_FIRE, x, y, z, g.dimension, 0)
        if not isValidEffect(e) then return nil, "The effect could not start." end
        attachEffectToPlayer(e, target, 0, 0, 0, BONE_SPINE1)
        playEffect(e)
        createTimer(function()
            if isValidEffect(e) then
                destroyEffect(e)
            end
        end, 9000, false)
        return "set " .. g.nameOf(target) .. " on fire (harmless)"
    end)
    P.scare = inRun(function(_, target)
        g.sound(target, "screamer", 1)
        g.sound(target, "sting", 1)
        g.hud(target, 'shake();flash("blood",1100,1)')
        return "scared " .. g.nameOf(target)
    end)
    P.drunk = inRun(function(_, target)
        setPlayerDrunkLevel(target, 9000)
        createTimer(function()
            if players[target] then
                setPlayerDrunkLevel(target, 0)
            end
        end, 20000, false)
        return "made " .. g.nameOf(target) .. " drunk"
    end)
    P.dance = playing(function(_, target)
        g.moves.play(target, "dance")
        return "made " .. g.nameOf(target) .. " dance"
    end)
    P.look = function(_, target, s, model)
        if model == 0 then
            s.disguise = nil
            setPlayerModel(target, g.skinOf(target))
            return "gave " .. g.nameOf(target) .. " their own look back"
        end
        for _, l in ipairs({ Catalog.skins, Catalog.zombies }) do
            for _, i in ipairs(l) do
                if i.model == model and not i.broken then
                    s.disguise = i.model
                    setPlayerModel(target, i.model)
                    return "changed the look of " .. g.nameOf(target)
                end
            end
        end
        return nil, "Choose a look."
    end
    P.down = playing(function(_, target, s)
        fly(target, false)
        s.landing = nil
        g.goDown(target)
        return "knocked down " .. g.nameOf(target)
    end)
    P.kill = inRun(function(_, target, s)
        if s.status == "dead" then return nil, "Already dead." end
        if s.spy then return nil, "They are watching someone." end
        s.fly, s.landing, s.pose = nil, nil, nil
        g.die(target)
        return "killed " .. g.nameOf(target)
    end)
    P.lobby = inRun(function(_, target)
        g.leave(target)
        return "sent " .. g.nameOf(target) .. " to the lobby"
    end)
    P.message = function(_, target, _, text)
        text = clean(text, 160)
        if not text then return nil, "Type a message." end
        g.pages(target, "notice(\"Message from an admin\"," .. js(text) .. ")")
        return "wrote to " .. g.nameOf(target) .. ": " .. text
    end
    P.warn = function(_, target, s, text)
        text = clean(text, 160)
        if not text then return nil, "Type a reason." end
        s.warns = (s.warns or 0) + 1
        g.pages(target, string.format('notice("Warning %d",%s)', s.warns, js(text)))
        return "warned " .. g.nameOf(target) .. ": " .. text
    end
    P.mute = function(_, target)
        local key = g.nameOf(target):lower()
        muted[key] = not muted[key] or nil
        setPlayerVoiceTransmitEnabled(target, not muted[key])
        g.hud(target, "mute(" .. tostring(muted[key] == true) .. ")")
        g.toast(target, muted[key] and "An admin muted your radio." or "You can use the radio again.")
        return (muted[key] and "muted " or "unmuted ") .. g.nameOf(target)
    end
    P.kick = function(id, target, _, text)
        if target == id then return nil, "You can't kick yourself." end
        text = clean(text, 160) or "No reason given"
        self.farewell(target, "You were kicked", text)
        everyone(g.nameOf(target) .. " was kicked: " .. text)
        return "kicked " .. g.nameOf(target) .. ": " .. text
    end
    P.ban = function(id, target, _, text, hours)
        if target == id then return nil, "You can't ban yourself." end
        text, hours = clean(text, 160) or "No reason given", whole(hours, 0, 24 * 365)
        if not hours then return nil, "Choose how long." end
        -- an address shared with an admin (same house, same computer) is left out, only the name is banned then
        local ip = getPlayerIPAddress(target) or ""
        for other in pairs(players) do
            if role(other) and getPlayerIPAddress(other) == ip then
                ip = ""
            end
        end
        local ban = {
            name = g.nameOf(target), ip = ip, reason = text, by = g.nameOf(id),
            until_at = hours == 0 and 0 or os.time() + hours * 3600,
        }
        accounts.ban(ban, function()
            for other in pairs(players) do
                if players[other].adminOpen then
                    books(other)
                end
            end
        end)
        self.farewell(target, "You are banned", banText(ban))
        everyone(ban.name .. " was banned: " .. text)
        return ("banned %s %s: %s"):format(ban.name, hours == 0 and "for good" or "for " .. hours .. " hours", text)
    end

    local function going(fn)
        return function(...)
            local r = cur and g.run() or IDLE
            if r.state == "idle" or r.state == "won" or r.state == "wiped" then return nil, "No run is going on." end
            return fn(r, ...)
        end
    end

    W.horde = going(function(_, _, n)
        n = whole(n, 1, 80)
        if not n then return nil, "1 to 80." end
        if not g.survivors(true)[1] then return nil, "Zombies need someone to hunt: everyone is hidden or down." end
        g.horde.rush(n)
        return "called a horde of " .. n
    end)
    W.special = going(function(_, _, kind)
        if type(kind) ~= "string" or not Horde.SPECIAL[kind] then return nil, "Choose a kind." end
        if not g.survivors(true)[1] then return nil, "Zombies need someone to hunt: everyone is hidden or down." end
        if not g.horde.special(kind, 10, 45) then return nil, "No hidden spot for it here." end
        return "called a " .. kind
    end)
    W.clear = going(function()
        local n = g.horde.alive
        g.horde.clear()
        return "removed " .. n .. " zombies"
    end)
    W.pause = going(function(r)
        r.paused = not r.paused or nil
        return r.paused and "stopped new zombies" or "let zombies come again"
    end)
    W.level = going(function(r, _, key)
        local l = type(key) == "string" and Director.LEVELS[key]
        if not l then return nil, "Choose a difficulty." end
        r.key, g.director.level, g.horde.damage, g.horde.cap = key, l, l.damage, l.cap
        g.tell("Difficulty: " .. l.name)
        return "set the difficulty to " .. l.name
    end)
    W.supplies = going(function(_, id)
        if not up(id) then return nil, "Join the run first." end
        local x, y = g.spot(id)
        local GUNS, items = { "rifle", "ak", "combat", "sniper" }, {}
        for _, k in ipairs(GUNS) do
            items[#items + 1] = { gun = k, q = 3 }
        end
        for _, k in ipairs({ "medkit", "medkit", "pills", "bomb" }) do
            items[#items + 1] = { key = k }
        end
        g.loot.crate(x, y, "Supply drop", items)
        g.sounds("gunpick", 0.7)
        g.tell("Supplies have arrived.")
        return "dropped supplies"
    end)
    W.healall = going(function()
        for t in pairs(cur.players) do
            if out(t) then
                if players[t].status == "dead" or players[t].status == "down" then
                    P.revive(nil, t, players[t])
                else
                    setPlayerHealth(t, 100)
                end
            end
        end
        return "healed and revived everyone"
    end)
    W.refillall = going(function()
        for t in pairs(cur.players) do
            if up(t) then
                g.give(t)
            end
        end
        g.sounds("levelup", 0.6)
        return "refilled everyone"
    end)
    W.bringall = going(function(_, id)
        if not up(id) then return nil, "Join the run first." end
        for t in pairs(cur.players) do
            if t ~= id and up(t) and role(t) ~= "head" then
                P.bring(id, t, players[t])
            end
        end
        return "brought everyone"
    end)
    W.checkpoint = going(function(r)
        if r.checkpoint or r.state ~= "level" then return nil, "The checkpoint can't be set now." end
        g.skip()
        return "set the checkpoint"
    end)
    W.gate = going(function(r)
        if r.state ~= "holdout" then return nil, "Nobody is holding out right now." end
        r.holdAt = g.now()
        return "ended the hold-out"
    end)
    W.restart = going(function(r)
        g.reset(r.checkpoint)
        return "restarted from the last checkpoint"
    end)
    W.win = going(function(r)
        r.began = r.began or g.now()
        g.win()
        return "finished the run"
    end)
    W.stop = function()
        if not cur then return nil, "No run is going on." end
        local l = {}
        for t in pairs(cur.players) do
            l[#l + 1] = t
        end
        for _, t in ipairs(l) do
            g.leave(t)
        end
        return "ended the run"
    end
    W.announce = function(_, text)
        text = clean(text, 200)
        if not text then return nil, "Type a message." end
        for t in pairs(players) do
            g.pages(t, 'notice("Announcement",' .. js(text) .. ")")
        end
        return "announced: " .. text
    end
    W.light = function(_, name)
        local l = type(name) == "string" and LIGHTS[name]
        if not l then return nil, "Choose a time." end
        if not cur then return nil, "No run is going on." end
        cur.light = name
        for t in pairs(cur.players) do
            setPlayerTime(t, l.hour, 0)
            setPlayerWeather(t, l.weather)
        end
        setDimensionEnvironmentSettings(cur.dimension, l.look or cur.def.night or g.night)
        return "changed the light to " .. name
    end
    W.unban = function(id, ban)
        ban = whole(ban, 1, 2^52)
        if not ban then return nil, "Choose a ban." end
        accounts.unban(ban, function() books(id) end)
        return "lifted ban " .. ban
    end

    -- only the head admin
    local H = {}

    function H.promote(id, target, s)
        if target == id or not s.account then return nil, "Only someone else with an account can be an admin." end
        s.account.admin = not s.account.admin
        accounts.setAdmin(s.account.id, s.account.admin and g.nameOf(id) or nil, function() books(id) end)
        if not s.account.admin then
            self.close(target)
            s.god, s.ghost = nil, nil
            if s.spy then
                unspy(target)
            end
            fly(target, false)
        end
        g.pages(target, "admin(" .. tostring(s.account.admin) .. ")")
        g.pages(
            target,
            s.account.admin and 'notice("You are an admin now","Press F2 to open the admin panel.")'
                or 'notice("You are no longer an admin","")'
        )
        return (s.account.admin and "made %s an admin" or "removed %s as admin"):format(g.nameOf(target))
    end

    function H.demote(id, account)
        account = whole(account, 1, 2^52)
        if not account then return nil, "Choose an admin." end
        for t, s in pairs(players) do
            if s.account and s.account.id == account and s.account.admin then return H.promote(id, t, s) end
        end
        accounts.setAdmin(account, nil, function() books(id) end)
        return "removed admin account " .. account
    end

    --- One request from the panel (or its own shortcuts). target is a player ID, or nil for the world.
    function self.act(id, what, target, a, b)
        local rank = role(id)
        if not rank or type(what) ~= "string" or players[id].leaving then return end
        local text, why
        if type(target) == "number" then
            target = math.tointeger(target)
            local s = target and players[target]
            local fn = P[what] or what == "promote" and rank == "head" and H.promote
            if not fn or not s then return g.panelToast(id, "They are gone.") end
            if s.leaving or not s.entered and what ~= "kick" and what ~= "ban" and what ~= "message" then
                return g.panelToast(id, "They are not in yet.")
            end
            if target ~= id and role(target) == "head" and what ~= "go" and what ~= "message" then
                return g.panelToast(id, "Nobody can do that to " .. Admin.OWNER .. ".")
            end
            cur = s.match
            text, why = fn(id, target, s, a, b)
        else
            local fn = W[what] or what == "demote" and rank == "head" and H.demote
            if not fn then return end
            cur = gameOf(id)
            text, why = fn(id, a, b)
        end
        if text then
            note(id, text)
        end
        if players[id] then
            g.panelToast(id, text and text:sub(1, 1):upper() .. text:sub(2) or why)
            state(id)
        end
    end

    function base.panelToast(id, text)
        if players[id].adminOpen then
            panelJs(id, "toast(" .. js(text or "That can't be done now.") .. ")")
        else
            g.toast(id, text or "")
        end
    end

    local beat = 0

    --- Ten times a second, from the game's own timer.
    function self.tick()
        beat = beat + 1
        if beat % 10 ~= 0 then return end
        for id, s in pairs(players) do
            if s.spy and not up(s.spy.target) then
                unspy(id)
                g.toast(id, "They can't be watched any more.")
            end
            if s.god and up(id) and (getPlayerHealth(id) or 100) < 100 then
                setPlayerHealth(id, 100)
            end
            if s.adminOpen then
                state(id)
            end
        end
    end

    --- Leaves nothing of a run behind on someone who goes back to the lobby.
    function self.reset(id)
        local s = players[id]
        s.fly, s.landing, s.pose, s.spy, s.frozen, s.god, s.ghost, s.disguise = nil, nil, nil, nil, nil, nil, nil, nil
        self.close(id)
    end

    self.isMuted = function(id) return muted[g.nameOf(id):lower()] == true end
    accounts.recent(function(rows)
        for i, r in ipairs(rows) do
            log[i] = { at = r.at, who = r.who, text = r.what }
        end
    end)
    return self
end

return Admin
