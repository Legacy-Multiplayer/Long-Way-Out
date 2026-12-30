-- One game of one lobby: its own copy of the map, its own horde, loot, voice channel and objectives. Several run side
-- by side in dimensions of their own. What there is to do on a map stands in maps/; this file plays it.
local Text = require("core.text")
local Maps = require("maps.maps")
local Catalog = require("shop.catalog")
local Accounts = require("core.accounts")
local Nav = require("game.nav")
local Horde = require("game.horde")
local Director = require("game.director")
local Moves = require("game.moves")
local Loot = require("game.loot")
local Radar = require("game.radar")
local Match = {}

local LOBBY, HUD = 1, 2
local HEAD = 9
local COINS = { kill = 1, rare = 15, checkpoint = 25, finish = 100 }
local REVIVE_MS, SELF_MS, HEAL_MS, REFILL_MS = 4000, 5000, 3000, 1500
local STRUGGLE = 9 -- taps to break free from a stalker alone
local BOMB_MS, BOMB_RANGE = 4500, 8
local BLEED_PER_SECOND, WIPE_MS, LOAD_MS = 2.2, 6000, 20000
local SETTLE_MS = 3000 -- loading counts as done when nothing new arrived for this long
local WALLS = COLLISION_WORLD + COLLISION_OBJECT
local NIGHT = {
    sceneBrightness = 1.0, ambientBrightness = 0.35, entityAmbientBrightness = 0.75, directionalBrightness = 0.15,
    ambientColor = 0x5A6680FF, skyColor = 0x060A12FF, farClip = 320, fogStart = 45,
}
Match.NIGHT = NIGHT
local function now() return getSystemTickCount() end
local js = Text.js

--- def: the map (maps/). level: a key of Director.LEVELS. g: what every game shares: page, toast, nameOf, skinOf, look,
--- models, wardrobe, admin, home(id) back to the lobby, changed() the lobby list, ended(won) when the game is over.
function Match.create(def, level, dimension, g)
    local Map, O, DIM = def.data, def.data.origin, dimension
    local players = {} -- playerId -> session, only of this game
    local run = { state = "idle", key = level, opened = {} } -- idle, safe, level, holdout, escape, wiped, won
    local m = { def = def, players = players, dimension = dimension, origin = O }
    local parts, marks, bombs, things, effects, labels = {}, {}, {}, {}, {}, {}
    local page, toast, nameOf, skinOf, look = g.page, g.toast, g.nameOf, g.skinOf, g.look
    local modelIds, wardrobe, admin = g.models, g.wardrobe, g.admin
    local nav, horde, director, toEnd, loot, voice, radar, showHit, placed

    local function each(fn)
        local ids = {}
        for id in pairs(players) do
            ids[#ids + 1] = id
        end
        for _, id in ipairs(ids) do
            if players[id] then
                fn(id, players[id])
            end
        end
    end

    local function tell(text) each(function(id) toast(id, text) end) end
    --- Sounds play in the HUD page: they work whatever GTA's radio volume is.
    local function sound(id, name, volume, loop)
        page(id, HUD, string.format('snd("%s",%.2f,%s)', name, volume or 0.8, tostring(loop == true)))
    end
    local function hush(id, name) page(id, HUD, 'hush("' .. name .. '")') end
    local function sounds(name, volume, loop) each(function(id) sound(id, name, volume, loop) end) end

    --- A sound somewhere in the world, quieter with distance.
    local function soundAt(name, x, y, range, volume)
        each(function(id)
            local px, py = getPlayerCoordinates(id)
            local d = px and math.sqrt((px - x)^2 + (py - y)^2) / range
            if d and d < 1 then
                sound(id, name, volume * (1 - d)^1.4)
            end
        end)
    end

    --- A radio line, once per run.
    local function radio(key)
        run.said = run.said or {}
        if run.said[key] then return end
        run.said[key] = true
        local l = def.story[key]
        if not l then return end
        each(function(id)
            page(
                id, HUD,
                string.format('radio("%s",%s,%s,%d)', l[4] or key, js(l[1]), js(l[2]), math.floor(l[3] * 1000))
            )
        end)
    end

    --- A player's position on the map's own coordinates.
    local function spot(id)
        local x, y, z = getPlayerCoordinates(id)
        if x then return x - O.x, y - O.y, z - O.z end
    end

    local function near(id, p, range)
        local x, y, z = spot(id)
        return x ~= nil and (x - p.x)^2 + (y - p.y)^2 <= range * range and math.abs(z - 1) < 3
    end

    local function inside(id, x0, y0, x1, y1)
        local x, y = spot(id)
        return x ~= nil and x > x0 and x < x1 and y > y0 and y < y1
    end

    local function inFinish(id)
        local b = def.finish.box
        return inside(id, b[1], b[2], b[3], b[4])
    end

    m.soundAt = soundAt
    m.radio = radio
    m.inFinish = inFinish

    local function survivors(up)
        local list = {}
        for id, s in pairs(players) do
            if s.ready
                and not s.ghost
                and not s.spy
                and (s.status == "up" or (s.status == "down" and not up))
                and getPlayerState(id) ~= PLAYER_STATE.WASTED then
                local x, y, z = getPlayerCoordinates(id)
                if x then
                    list[#list + 1] = { id = id, x = x, y = y, z = z }
                end
            end
        end
        return list
    end

    --- The gun in a survivor's hands that a reported weapon ID belongs to.
    local function heldGun(s, weaponId)
        for _, held in ipairs({ s.side, s.gun }) do
            if Catalog.isWeapon(held.gun, weaponId) then return held end
        end
    end

    local function give(id)
        local s = players[id]
        clearPlayerWeapons(id)
        for _, held in ipairs({ s.side, s.gun }) do
            local weapon = look(id, held.gun)
            givePlayerWeapon(id, weapon, Loot.guns[held.gun].ammo)
            setPlayerArmedWeapon(id, weapon)
        end
    end

    local function takeGun(id, gun)
        local s = players[id]
        local slot = Loot.guns[gun.gun].side and "side" or "gun"
        local old = s[slot]
        s[slot] = gun
        if slot == "gun" then
            give(id)
            -- a new sidearm replaces the old one and leaves the main gun's ammo alone
        elseif not old or old.gun ~= gun.gun then
            local weapon = look(id, gun.gun)
            givePlayerWeapon(id, weapon, Loot.guns[gun.gun].ammo)
            setPlayerArmedWeapon(id, weapon)
        end
        if old and old.gun ~= "pistol" then return old end
    end

    -- Objectives
    local function putObject(model, x, y, z, turn, distance)
        local o = createWorldObject(model, O.x + x, O.y + y, O.z + z, 0, 0, turn or 0, distance or 120, DIM)
        things[#things + 1] = o
        return o
    end

    local function takeAway(o)
        for i = #things, 1, -1 do
            if things[i] == o then
                table.remove(things, i)
            end
        end
        if isWorldObjectValid(o) then
            removeWorldObject(o)
        end
    end

    m.put = putObject
    m.takeAway = takeAway
    m.model = function(name) return modelIds[name] end

    --- Opens or closes doors and gates: { doorA = true }. at once, or sliding.
    local function setParts(want, atOnce)
        for _, p in ipairs(def.parts) do
            local open = want[p.key]
            if open ~= nil then
                local x, y, z = O.x + p.x + (open and p.move[1] or 0), O.y + p.y + (open and p.move[2] or 0), O.z
                    + p.z
                    + (open and p.move[3] or 0)
                if atOnce then
                    setWorldObjectCoordinates(parts[p.key], x, y, z)
                else
                    moveWorldObject(parts[p.key], x, y, z, p.slow and p.slow / math.max(5, run.holdFor or 5) or 2.2)
                    if p.sound then
                        m.soundAt(p.sound, x, y, 60, 0.9)
                    end
                end
                run.opened[p.key] = open
                -- what still moves is not walkable yet: a slow part opens its cells with `cleared`
                if not (open and p.slow and not atOnce) then
                    nav.setShut(p.shut[1], p.shut[2], p.shut[3], p.shut[4], not open)
                end
            end
        end
    end

    m.setParts = setParts
    m.cleared = function(key)
        for _, p in ipairs(def.parts) do
            if p.key == key then
                nav.setShut(p.shut[1], p.shut[2], p.shut[3], p.shut[4], false)
            end
        end
    end

    --- Moves the team on to an objective.
    local function go(key)
        local step = def.steps[key]
        run.step, run.state, run.holdAt, run.holdFor = step, step.phase, nil, nil
        if step.hold then
            run.holdFor = math.floor(Director.LEVELS[run.key].hold * step.hold)
            run.holdAt = now() + run.holdFor * 1000
        end
        director.set(step.phase == "safe" and "off" or step.phase, now(), run.holdFor)
        if step.open then
            setParts(step.open)
        end
        if step.radio then
            m.radio(step.radio)
        end
        if step.begin then
            step.begin(m)
        end
    end

    m.go = go

    local function stepGoal()
        local s = run.step
        if not s then return end
        if s.finish then
            for id, p in pairs(players) do
                if p.ready and m.inFinish(id) then return "Close the door", "Everyone has to be inside" end
            end
        end
        return s.goal[1], type(s.goal[2]) == "function" and s.goal[2](m) or s.goal[2]
    end

    --- Where this survivor should go now, in map coordinates.
    local function target(id)
        local s = run.step
        local t = s and (type(s.target) == "function" and s.target(m, id) or s.target)
        return type(t) == "table" and t or nil
    end

    --- Everything there is to go to in this objective: what to use, or else the place to reach.
    local function goals()
        local step = run.step
        if not step or run.state == "won" or run.state == "wiped" then return {} end
        return type(step.marks) == "function" and step.marks(m)
            or step.marks
            or (type(step.target) == "table" and { step.target })
            or {}
    end

    --- An arrow over each of them, and its name, which shows through the walls from anywhere on the map.
    local function updateMarks()
        local want = {}
        for _, p in ipairs(goals()) do
            want[p.x .. "," .. p.y .. (p.sign or run.step.sign)] = p
        end
        for key, k in pairs(marks) do
            if not want[key] then
                takeAway(k.object)
                if k.label then
                    removeWorldLabel(k.label)
                end
                marks[key] = nil
            end
        end
        for key, p in pairs(want) do
            local k = marks[key]
            if not k then
                k = { object = putObject(1318, p.x, p.y, p.h or 3), x = p.x, y = p.y, z = p.h or 3 }
                setWorldObjectScale(k.object, 1)
                local label = createWorldLabel(
                    p.sign or run.step.sign, 0xC6F05AFF, O.x + p.x, O.y + p.y, O.z + k.z + 0.9, 400, DIM, false
                )
                if label and label >= 0 then
                    k.label = label
                end
                marks[key] = k
            end
            k.up = not k.up
            moveWorldObject(k.object, O.x + k.x, O.y + k.y, O.z + k.z + (k.up and 0.25 or 0), 0.28)
        end
    end

    -- the way people really have to walk, not a line through the walls: on the radar, on the ground and in metres
    local ways, wayAge = {}, 0

    local function guide(id)
        local t = players[id].status == "up" and target(id) or nil
        local x, y = getPlayerCoordinates(id)
        local k = t and x and nav.at(x, y)
        if not k then
            radar.way(id)
            return "guide()"
        end
        local name = t.x .. "," .. t.y .. ":" .. nav.version
        local way = ways[name]
        if not way then
            local goal = nav.at(O.x + t.x, O.y + t.y)
            if not goal then
                radar.way(id)
                return "guide()"
            end
            wayAge = wayAge + 1
            if wayAge > 12 then
                ways, wayAge = {}, 1
            end
            way = nav.flow({ goal })
            ways[name] = way
        end
        radar.way(id, way, k)
        return way[k] and string.format("guide(%d)", math.floor(way[k] / 10 + 0.5)) or "guide()"
    end

    --- What pressing E would do here: { key, text, ms, go }.
    local function offer(id)
        local s = players[id]
        if s.pinned then
            return { key = "struggle", text = "Tap to break free", go = function() return "struggle" end }
        end
        if s.status == "down" then
            local with = loot.count(id, "medkit") > 0 and "medkit" or loot.count(id, "pills") > 0 and "pills"
            if with then
                return {
                    key = "self",
                    text = "Hold to get up with your " .. (with == "medkit" and "medkit" or "painkillers"),
                    ms = SELF_MS,
                    sound = "bandage",
                    go = function()
                        loot.spend(id, with)
                        return "up"
                    end,
                }
            end
            return
        end
        if s.status ~= "up" then return end
        for other, o in pairs(players) do
            if other ~= id and o.pinned then
                local x, y = spot(other)
                if x and near(id, { x = x, y = y }, 2.6) then
                    return {
                        key = "shove", text = "Pull it off " .. nameOf(other), move = "smash",
                        go = function() return "shove", other end,
                    }
                end
            elseif other ~= id and o.status == "down" then
                local x, y = spot(other)
                if x and near(id, { x = x, y = y }, 2.2) then
                    return {
                        key = "revive" .. other, text = "Hold to help " .. nameOf(other) .. " up", ms = REVIVE_MS,
                        move = "help", sound = "bandage", go = function() return "revive", other end,
                    }
                end
            end
        end
        local step = run.step
        if step and step.finish and inFinish(id) and near(id, def.finish.door, 3.2) then
            local missing = 0
            for other, o in pairs(players) do
                if o.ready and (o.status == "up" or o.status == "down") and not inFinish(other) then
                    missing = missing + 1
                end
            end
            if missing > 0 then
                return {
                    key = "wait" .. missing,
                    text = missing .. (missing == 1 and " survivor is" or " survivors are") .. " still outside",
                }
            end
            return { key = "close", text = "Close the door", move = "door", go = function() return "close" end }
        end
        local o = step and step.offer and step.offer(m, id, near)
        if o then return o end
        local box, boxD = loot.near(id, true)
        local px, py = spot(id)
        for _, p in ipairs(def.refill) do
            if s.gun and near(id, p, 1.9) and not (box and boxD < (px - p.x)^2 + (py - p.y)^2) then
                return {
                    key = "refill", text = "Hold to refill ammo", ms = REFILL_MS, move = "search", sound = "gunpick",
                    go = function() return "refill" end,
                }
            end
        end
        if box then
            return { key = "box" .. box.id, text = "Search: " .. box.title, go = function() return "box", box end }
        end
    end

    -- A survivor's state
    local function stopUse(id)
        local s = players[id]
        if s and s.use then
            if s.use.sound then
                hush(id, s.use.sound)
            end
            if s.use.move and s.status == "up" then
                Moves.stop(id)
            end
            s.use = nil
            page(id, HUD, "progress(0)")
        end
    end

    local function standUp(id, health)
        local s = players[id]
        local was = s.status
        s.status, s.bleed, s.pinned = "up", nil, nil
        setPlayerHealth(id, health)
        setPlayerControllable(id, not s.frozen)
        if was == "down" then
            Moves.play(id, "getup")
        else
            Moves.stop(id)
        end
        page(id, HUD, "state('up')")
    end

    local function goDown(id)
        local s = players[id]
        if s.status ~= "up" then return end
        stopUse(id)
        loot.close(id, true)
        if s.pinned then
            horde.letGo(id)
            s.pinned = nil
        end
        if def.lost then
            def.lost(m, id)
        end
        s.status, s.bleed = "down", 100
        setPlayerHealth(id, 100)
        setPlayerControllable(id, false)
        Moves.chain(id, "fall", 700, "down")
        page(id, HUD, "state('down')")
        sound(id, "sting", 0.7)
        if survivors(true)[1] then
            radio("down")
        end
        for other, o in pairs(players) do
            if other ~= id then
                toast(other, nameOf(id) .. " is down! Help them up.")
            end
        end
    end

    --- A stalker let go.
    local function release(id)
        local s = players[id]
        if not s or not s.pinned then return end
        s.pinned = nil
        page(id, HUD, "pinned(false)")
        if s.status == "up" then
            setPlayerControllable(id, not s.frozen)
            Moves.play(id, "getup")
        end
    end

    local function watch(id)
        -- a dead survivor follows a teammate
        for other, o in pairs(players) do
            if other ~= id and o.status == "up" then
                players[id].watching = other
                spectatePlayer(id, other, SPECTATE_MODE_FOLLOW)
                return
            end
        end
    end

    local function die(id)
        local s = players[id]
        if s.status == "dead" then return end
        stopUse(id)
        loot.close(id, true)
        if def.lost then
            def.lost(m, id)
        end
        s.status, s.bleed, s.pinned = "dead", nil, nil
        wardrobe.undress(id)
        Moves.stop(id)
        clearPlayerWeapons(id)
        setPlayerHealth(id, 100)
        setPlayerControllable(id, false)
        setPlayerSpectating(id, true)
        watch(id)
        page(id, HUD, "state('dead')")
        for other, o in pairs(players) do
            if other ~= id then
                toast(other, nameOf(id) .. " is dead.")
            end
        end
    end

    local function putAt(id, p, slot)
        local s = players[id]
        if s.status == "dead" then
            -- leaving spectate mode respawns the player; onPlayerSpawn finishes the job
            s.status, s.at = "returning", { p = p, slot = slot }
            return setPlayerSpectating(id, false)
        end
        if s.spy then
            s.spy, s.at = nil, { p = p, slot = slot }
            return setPlayerSpectating(id, false)
        end
        s.watching, s.at, s.floor = nil, nil, { x = O.x + p.x, y = O.y + p.y }
        setPlayerDimension(id, DIM)
        setPlayerInterior(id, 0)
        local a = slot * math.pi / 2
        setPlayerCoordinates(id, O.x + p.x + math.cos(a) * 0.9, O.y + p.y + math.sin(a) * 0.9, O.z + 1.15)
        setPlayerModel(id, skinOf(id))
        wardrobe.dress(id)
        standUp(id, 100)
        give(id)
    end

    local function flashlight(id)
        local s = players[id]
        if s.light then
            destroyWorldLight(s.light)
            s.light = nil
        end
        if not s.out then return end
        local light = createWorldLight(LIGHT_SPOT, O.x, O.y, O.z, 0xFFF2D8FF, 32, DIM, 0)
        if light and light >= 0 then
            setWorldLightCone(light, 13, 27)
            attachWorldLight(light, { target = LIGHT_ATTACH_PLAYER_CAMERA, entityId = id })
            setWorldLightEnabled(light, s.torch ~= false)
            s.light = light
        end
    end

    -- The run
    local function quiet()
        for _, name in ipairs({ "generator", "bell", "music_horde" }) do
            each(function(id) hush(id, name) end)
        end
    end

    local function reset(checkpoint)
        horde.clear()
        bombs, horde.lure = {}, nil
        if run.smoke then
            destroyEffect(run.smoke)
            run.smoke = nil
        end
        run.holdFor = nil
        loot.lay(Map.supplies, def.crates)
        local shut = {}
        for _, p in ipairs(def.parts) do
            shut[p.key] = p.open == true
        end
        for key, open in pairs(checkpoint and def.checkpoint.open or {}) do
            shut[key] = open
        end
        setParts(shut, true)
        if def.reset then
            def.reset(m, checkpoint)
        end
        if checkpoint then
            director.start(Director.LEVELS[run.key], now())
        end
        go(checkpoint and def.checkpoint.step or "safe")
        local slot = 0
        each(function(id, s)
            if s.ready then
                putAt(id, checkpoint and def.checkpoint or def.start, slot)
            end
            page(id, HUD, "ended()")
            slot = slot + 1
        end)
        quiet()
    end

    local function earn(id, coins, kills)
        local s = players[id]
        if s then
            coins = math.floor(coins + 0.5)
            s.kills = s.kills + kills
            if s.account then
                s.coins = s.coins + coins
            end
            Accounts.earn(id, coins, kills)
        end
    end

    local function wipe()
        run.state, run.at = "wiped", now() + WIPE_MS
        director.phase = "off"
        horde.pending = 0
        each(function(id) loot.close(id, true) end)
        quiet()
        sounds("lost", 0.9)
        run.music = false
        run.said = run.said or {}
        run.said.wipe = nil
        radio("wipe")
        each(function(id)
            page(
                id, HUD,
                "wiped(" .. js("Back to " .. (run.checkpoint and def.checkpoint.name or def.start.name) .. "…") .. ")"
            )
        end)
    end

    local function checkpoint()
        run.checkpoint = true
        each(function(id, s)
            if s.status == "dead" and s.ready then
                putAt(id, def.checkpoint, math.random(0, 3))
            end
            earn(id, COINS.checkpoint, 0)
        end)
        sounds("safe", 0.5)
        if def.checkpoint.radio then
            radio(def.checkpoint.radio)
        end
        tell("Checkpoint: " .. def.checkpoint.name)
    end

    --- For admins: straight to the checkpoint's part of the map, wherever everyone stands.
    function m.skip()
        if not def.steps[def.checkpoint.step] then return end
        setParts(def.checkpoint.open)
        if run.step.key ~= def.checkpoint.step then
            go(def.checkpoint.step)
        end
        checkpoint()
    end

    local function win()
        run.state, run.at = "won", now() + 14000
        director.phase = "off"
        setParts(def.won)
        horde.clear()
        each(function(id, s)
            loot.close(id, true)
            if s.status == "up" then
                Moves.play(id, "cheer")
            end
        end)
        quiet()
        sounds("safe", 0.9)
        radio(def.finish.radio)
        local rank = Director.LEVELS[run.key]
        local seconds = math.floor((now() - (run.began or now())) / 1000)
        each(function(id, s)
            s.loot = s.status ~= "dead" and loot.cashIn(id) or 0
            if s.status ~= "dead" then
                earn(id, COINS.finish * rank.pay * (def.pay or 1) + s.loot, 0)
            end
            local list = {}
            for other, o in pairs(players) do
                list[#list + 1] = string.format(
                    '{"name":%s,"kills":%d,"alive":%s}', js(nameOf(other)), o.kills, tostring(o.status ~= "dead")
                )
            end
            page(
                id, HUD,
                string.format(
                    'won({"map":%s,"img":"%s","list":[%s],"time":%d,"coins":%d,"level":"%s","loot":%d,"notes":%d,"allNotes":%d})',
                    js(def.name), def.pictures[1], table.concat(list, ","), seconds, s.account and s.coins or -1,
                    rank.name, s.loot, s.noteCount or 0, #def.notes
                )
            )
        end)
        g.ended(m)
    end

    local function act(id, what, arg)
        local s = players[id]
        if what == "run" then
            arg()
        elseif what == "up" then
            standUp(id, 40)
        elseif what == "revive" then
            if players[arg] and players[arg].status == "down" then
                standUp(arg, 35)
            end
        elseif what == "open" and run.state == "safe" then
            run.began = run.began or now()
            director.start(Director.LEVELS[run.key], now())
            go(def.first)
        elseif what == "close" and run.step.finish and run.state ~= "won" then
            win()
        elseif what == "box" then
            loot.open(id, arg)
        elseif what == "refill" then
            give(id)
            sound(id, "levelup", 0.6)
        elseif what == "shove" then
            horde.letGo(arg, true)
            sound(id, "claw2", 0.8)
            release(arg)
        elseif what == "struggle" then
            s.struggle = (s.struggle or 0) + 1
            page(id, HUD, "struggle(" .. math.floor(s.struggle / STRUGGLE * 100) .. ")")
            if s.struggle >= STRUGGLE then
                horde.letGo(id, true)
                release(id)
            end
        end
    end

    local function pressUse(id, down)
        local s = players[id]
        if not s or not s.ready or run.state == "wiped" or run.state == "won" then return end
        if not down then return stopUse(id) end
        if s.panel then return now() - s.panel.at > 350 and loot.close(id) or nil end
        if s.use then return end
        local o = offer(id)
        if not o or not o.go then return end
        if o.ms then
            s.use = { key = o.key, till = now() + o.ms, go = o.go, move = o.move, sound = o.sound }
            if o.move and s.status == "up" then
                Moves.play(id, o.move)
            end
            if o.sound then
                sound(id, o.sound, 0.8, true)
            end
            page(id, HUD, "progress(" .. o.ms .. ")")
        else
            if o.move then
                Moves.play(id, o.move)
            end
            act(id, o.go())
        end
    end

    local function plantBomb(id)
        local x, y, z = getPlayerCoordinates(id)
        Moves.play(id, "take")
        local b = {
            x = x, y = y, z = z, by = id, at = now() + BOMB_MS, beep = 0,
            object = createWorldObject(1252, x, y, z - 0.9, 0, 0, 0, 60, DIM),
        }
        b.light = createWorldLight(LIGHT_POINT, x, y, z - 0.6, 0xFF2010FF, 6, DIM, 0)
        bombs[#bombs + 1] = b
        horde.lure = { x = x, y = y, z = z, till = b.at }
        horde.wake(x, y, 45)
    end

    --- Uses something from the backpack; also called when ammo is taken from a box. False when it makes no sense now.
    local function useItem(id, kind)
        local s = players[id]
        if not s or s.status ~= "up" or s.use or s.pinned then return false end
        if kind == "ammo" then
            if not s.gun then return false end
            loot.spend(id, "ammo")
            give(id)
            return true
        end
        if loot.count(id, kind) == 0 then
            toast(id, "You have no " .. Loot.items[kind].name:lower() .. ".")
            return false
        end
        if kind == "bomb" then
            loot.spend(id, "bomb")
            plantBomb(id)
            return true
        end
        local health = getPlayerHealth(id) or 0
        if health >= 99 then
            toast(id, "You're not hurt.")
            return false
        end
        loot.close(id, true)
        if kind == "pills" then
            loot.spend(id, "pills")
            sound(id, "rattle", 0.8)
            Moves.play(id, "pills")
            Moves.hold(id, 2709, 1900, DIM)
            createTimer(function()
                if players[id] == s and s.status == "up" then
                    Moves.stop(id)
                    setPlayerHealth(id, math.min(100, (getPlayerHealth(id) or 0) + 40))
                end
            end, 1900, false)
            return true
        end
        s.use = {
            key = "heal", till = now() + HEAL_MS, move = "heal", sound = "bandage", go = function() return "heal" end,
        }
        Moves.play(id, "heal")
        Moves.hold(id, modelIds.cw_medkit, HEAL_MS, DIM, 0.55)
        sound(id, "bandage", 0.9)
        page(id, HUD, "progress(" .. HEAL_MS .. ")")
        return true
    end

    local function openBag(id)
        local s = players[id]
        if not s or not s.ready or s.status ~= "up" or s.use or s.pinned then return end
        if s.panel then return now() - s.panel.at > 350 and loot.close(id) or nil end
        loot.open(id, nil)
    end

    -- In and out
    m.startPoint = function() return run.checkpoint and def.checkpoint or def.start end

    --- Takes someone out of this game; the caller brings them to the lobby.
    function m.remove(id, gone)
        local s = players[id]
        if not s then return end
        if def.lost then
            def.lost(m, id)
        end
        radar.leave(id, gone)
        m.clearHits(nil, id, gone)
        s.cross, s.bullet = nil, nil
        if s.use then
            stopUse(id)
        end
        loot.close(id, true)
        if s.pinned then
            horde.letGo(id)
            s.pinned = nil
        end
        if s.light then
            destroyWorldLight(s.light)
            s.light = nil
        end
        if not gone then
            local a = Accounts.of(id)
            if a then
                Accounts.save(a)
            end
            admin.reset(id)
            -- while the page is still theirs: leaving spectate mode respawns them, already as someone in the lobby
            s.wasDead = s.status == "dead" or s.status == "returning" or s.spy ~= nil
        end
        players[id] = nil
        s.out, s.match, s.ready, s.status, s.use, s.watching, s.at = nil, nil, nil, nil, nil, nil, nil
        for other, o in pairs(players) do
            if o.watching == id then
                o.watching = nil
            end
        end
        setPlayerTime(id, 0, 0)
        setPlayerWeather(id, 9)
        if not next(players) then
            m.empty = true
        end
    end

    function m.join(id, s)
        if run.state == "idle" then
            reset(false)
        end
        s.out, s.match, s.ready, s.status = true, m, false, "loading"
        s.kills, s.coins, s.sent, s.prompt = 0, 0, {}, nil
        s.side = { gun = "pistol", q = 1 }
        s.gun = run.checkpoint and { gun = "rifle", q = 1 } or nil
        s.bag, s.notes, s.noteCount = {}, {}, 0
        s.loadBy = now() + LOAD_MS
        s.loaded, s.loadedAt, s.floor, s.can = 0, now() + 2000, nil, nil
        players[id], m.empty = s, nil
        radar.show(id)
        attachPlayerToVoiceChannel(id, voice)
        g.changed()
        -- the map loads while the HUD's cover is up; nobody stands on a floor that isn't there yet
        setPlayerDimension(id, DIM)
        setPlayerCoordinates(id, O.x + def.start.x, O.y + def.start.y, O.z + 1.15)
        setPlayerControllable(id, false)
    end

    --- Everything the HUD page has to know when it starts, or starts again.
    function m.hud(id)
        local s = players[id]
        s.sent = {}
        page(id, HUD, string.format("place(%s,%s)", js(def.name), js(def.pictures[1])))
        if s.ready then
            page(id, HUD, "begin()")
            page(id, HUD, "state('" .. s.status .. "')")
            if admin.role(id) then
                page(id, HUD, "admin(true)")
            end
            page(id, HUD, "mute(" .. tostring(admin.isMuted(id)) .. ")")
            sound(id, "ambience", 0.5, true)
        end
        page(id, HUD, "volume(" .. (s.volume or 80) .. ")")
    end

    local function finishLoading(id, s, t)
        -- The client streams models in and out by itself, so its report is only a hint: start when everything is in,
        -- when nothing new has arrived for a while, or at the time limit. The fall guard covers a floor that comes
        -- later.
        local loaded = 0
        for _, model in ipairs(def.pieces) do
            if getPlayerCustomModelState(id, model) == MODEL.STATE_LOADED then
                loaded = loaded + 1
            end
        end
        if loaded > s.loaded then
            s.loaded, s.loadedAt = loaded, math.max(s.loadedAt, t)
        end
        local settled = s.loaded > 0 and t - s.loadedAt >= SETTLE_MS
        page(
            id, HUD,
            string.format(
                "loading(%d)", math.floor(math.max(s.loaded / #def.pieces, 1 - (s.loadBy - t) / LOAD_MS) * 100)
            )
        )
        if loaded < #def.pieces and not settled and t < s.loadBy then return end
        s.ready = true
        s.status = "up"
        if run.state == "wiped" or run.state == "won" then return end
        local where = run.checkpoint and def.checkpoint or def.start
        -- join next to a teammate once the team has left the safe house
        local mate
        if run.state ~= "safe" then
            for other, o in pairs(players) do
                if other ~= id and o.status == "up" then
                    local x, y = spot(other)
                    if x then
                        mate = { x = x, y = y }
                    end
                    break
                end
            end
        end
        putAt(id, mate or where, id % 4)
        if mate then
            setPlayerCoordinates(id, O.x + mate.x, O.y + mate.y, O.z + 1.15)
        end
        flashlight(id)
        page(id, HUD, "begin()")
        if admin.role(id) then
            page(id, HUD, "admin(true)")
        end
        page(id, HUD, "mute(" .. tostring(admin.isMuted(id)) .. ")")
        sound(id, "ambience", 0.5, true)
        if not (run.said or {}).intro then
            radio("intro")
        end
    end

    --- Someone's body came back: after watching, after a fall.
    function m.spawned(id, s)
        if s.at then
            putAt(id, s.at.p, s.at.slot)
            flashlight(id)
        elseif s.ready then
            putAt(id, run.checkpoint and def.checkpoint or def.start, id % 4)
            flashlight(id)
            if run.state ~= "safe" then
                die(id)
            end
        end
    end

    -- The loop
    local beat = 0

    local function send(id, s, name, code)
        if s.sent[name] ~= code then
            s.sent[name] = code
            page(id, HUD, code)
        end
    end

    m.send = send

    --- The gun in hand and its ammunition. The game reports both about ten times a second.
    local UNLIMITED, RELOADING = 9000, 4

    local function showGun(id, s, t)
        local weapon = s.status == "up" and getPlayerSelectedWeapon(id)
        local w = weapon and Catalog.held(weapon)
        if weapon ~= s.inHand then
            s.inHand, s.inHandAt = weapon, t
        end
        if not w then return send(id, s, "gun", "gun()") end
        local held = heldGun(s, weapon)
        local code = string.format("gun(%s,%s,%d)", js(w.name), js(w.picture), held and held.q or 1)
        if s.sent.gun ~= code then
            s.sent.ammo = nil
        end -- the page empties the numbers with every new gun
        send(id, s, "gun", code)
        local clip, all = getPlayerClipAmmo(id) or 0, getPlayerCurrentAmmo(id) or 0
        local size = Loot.guns[w.type].clip
        local busy = getPlayerWeaponState(id) == RELOADING and clip < math.min(size, all)
        -- just after a switch the count still belongs to the other gun
        if clip == 0 and all > 0 and t - s.inHandAt < 500 then return end
        send(
            id, s, "ammo",
            string.format(
                "ammo(%d,%d,%d,%s)", clip, all >= UNLIMITED and -1 or math.max(0, all - clip), size, tostring(busy)
            )
        )
    end

    local function rules(t)
        if run.state == "wiped" and t >= run.at then return reset(run.checkpoint) end
        if run.state == "won" and t >= run.at then
            local out = {}
            each(function(id) out[#out + 1] = id end)
            for _, id in ipairs(out) do
                g.home(id)
            end
            return
        end
        if run.state ~= "level" and run.state ~= "holdout" and run.state ~= "escape" then return end
        local standing, people, step = 0, {}, run.step
        each(function(id, s)
            if s.status == "up" then
                standing = standing + 1
                local x, y = getPlayerCoordinates(id)
                people[#people + 1] = { cell = x and nav.at(x, y), health = getPlayerHealth(id) or 100 }
                for _, z in ipairs(def.lines or {}) do
                    if inside(id, z[2], z[3], z[4], z[5]) and not (z[6] and run.step ~= def.steps[z[6]]) then
                        radio(z[1])
                    end
                end
            elseif s.status == "down" and (loot.count(id, "medkit") > 0 or loot.count(id, "pills") > 0) then
                standing = standing + 1 -- can still get up alone
            elseif s.status == "loading" or s.status == "returning" then
                standing = standing + 1
            end
        end)
        if standing == 0 then return wipe() end
        -- the next objective: someone got there, or the time to hold out is over
        if step.reach then
            local b, there = step.reach, false
            each(function(id, s)
                if s.status == "up" and inside(id, b[1], b[2], b[3], b[4]) then
                    there = true
                end
            end)
            if there then
                go(step.next)
                if step.checkpoint and not run.checkpoint then
                    checkpoint()
                end
            end
        elseif run.holdAt and t >= run.holdAt then
            quiet()
            run.music = false
            if step.done then
                step.done(m)
            end
            go(step.next)
            if step.checkpoint and not run.checkpoint then
                checkpoint()
            end
        end
        if not run.paused then
            director.tick(t, people)
        end
    end

    --- Puts a survivor back on the last good spot when the floor under them was not there.
    local function fallGuard(id, s)
        if s.status ~= "up" and s.status ~= "down" then return end
        local x, y, z = getPlayerCoordinates(id)
        if not x then return end
        if z < O.z - 2.5 then
            local f = s.floor or { x = O.x + def.start.x, y = O.y + def.start.y }
            setPlayerCoordinates(id, f.x, f.y, O.z + 1.3)
        elseif z > O.z + 0.7 and z < O.z + 1.6 then
            local k = nav.at(x, y)
            if k then
                s.floor = nav.nodes[k]
            end
        end
    end

    local function tickBombs(t)
        for i = #bombs, 1, -1 do
            local b = bombs[i]
            if t >= b.at then
                table.remove(bombs, i)
                if isWorldObjectValid(b.object) then
                    removeWorldObject(b.object)
                end
                destroyWorldLight(b.light)
                playEffectOnce(FX_EXPLOSION_LARGE, b.x, b.y, b.z - 0.4, 2500, DIM, 0)
                soundAt("boom", b.x, b.y, 140, 1)
                local hit = {}
                for id in pairs(horde.members) do
                    local x, y = getNPCCoordinates(id)
                    if x and (x - b.x)^2 + (y - b.y)^2 < BOMB_RANGE^2 then
                        hit[#hit + 1] = id
                    end
                end
                for _, id in ipairs(hit) do
                    applyEntityDamage(ENTITY_NPC, id, 1000, ENTITY_PLAYER, b.by, 51, 3)
                end
            elseif t >= b.beep then
                b.beep = t + math.max(120, (b.at - t) / 6)
                soundAt("beep", b.x, b.y, 50, 0.9)
            end
        end
    end

    function m.tick(t)
        beat = beat + 1
        horde.tick(t)
        loot.tick(t)
        tickBombs(t)
        m.clearHits(t)
        if beat % 5 == 0 then
            radar.ground()
        end
        if beat % 10 == 0 then
            updateMarks()
            local list = {}
            for i, p in ipairs(goals()) do
                list[i] = { x = O.x + p.x, y = O.y + p.y }
            end
            each(function(id) radar.icons(id, list) end)
            local n = run.holdAt and run.step.noise
            if n then
                each(function(id)
                    local x, y = spot(id)
                    if x then
                        page(
                            id, HUD,
                            string.format(
                                'level("%s",%.2f)', n[1],
                                0.9 * math.max(0.08, 1 - math.sqrt((x - n[2])^2 + (y - n[3])^2) / 80)
                            )
                        )
                    end
                end)
            end
            -- hordes bring their music along
            local busy = horde.pending > 0 or run.holdAt ~= nil or run.state == "escape"
            for id in pairs(horde.members) do
                if horde.members[id].awake then
                    busy = busy or horde.alive > 24
                end
            end
            if busy ~= run.music and run.state ~= "idle" and run.state ~= "won" and run.state ~= "wiped" then
                run.music = busy
                if busy then
                    sounds("music_horde", 0.5, true)
                else
                    each(function(id) hush(id, "music_horde") end)
                end
            end
        end
        if beat % 32 == 0 then
            -- the dead nearby can be heard
            for id in pairs(horde.members) do
                if math.random(#nav.cells) % 3 == 0 then
                    local x, y = getNPCCoordinates(id)
                    if x then
                        soundAt("groan" .. math.random(4), x, y, 26, 0.7)
                    end
                    break
                end
            end
        end
        if beat % 2 == 0 then
            rules(t)
        end
        each(function(id, s)
            if not s.ready then
                if beat % 5 == 0 then
                    finishLoading(id, s, t)
                end
                return
            end
            if beat % 3 == 0 then
                fallGuard(id, s)
            end
            if s.hud then
                showGun(id, s, t)
            end
            if s.use then
                local o = s.use.key ~= "heal" and offer(id)
                if s.use.key ~= "heal" and (not o or o.key ~= s.use.key) then
                    stopUse(id)
                elseif t >= s.use.till then
                    local go = s.use.go
                    stopUse(id)
                    local what, arg = go()
                    if what == "heal" then
                        if loot.spend(id, "medkit") then
                            sound(id, "levelup", 0.5)
                            setPlayerHealth(id, math.min(100, (getPlayerHealth(id) or 0) + 80))
                        end
                    else
                        act(id, what, arg)
                    end
                end
            end
            if s.status == "down" and t - (s.bledAt or 0) >= 500 then
                s.bledAt = t
                s.bleed = s.bleed - BLEED_PER_SECOND / 2
                if s.bleed <= 0 then
                    die(id)
                end
            end
            if beat % 2 == 0 and s.hud then
                local over = run.state == "won" or run.state == "wiped"
                local o = not over and offer(id)
                send(
                    id, s, "prompt",
                    o and string.format("prompt(%s,%s)", js(o.text), tostring(o.go ~= nil)) or "prompt()"
                )
                if not over then
                    send(id, s, "guide", guide(id))
                else
                    radar.way(id)
                end
            end
            if beat % 3 == 0 and s.hud then
                local health = s.status == "down" and s.bleed or getPlayerHealth(id) or 0
                send(
                    id, s, "me",
                    string.format(
                        "me(%d,%d,%d,%d,%d,%d)", math.max(0, math.ceil(health)), loot.count(id, "medkit"),
                        loot.count(id, "pills"), s.kills, s.account and s.coins or -1, loot.count(id, "bomb")
                    )
                )
                local list = {}
                for other, p in pairs(players) do
                    if other ~= id and p.ready then
                        list[#list + 1] = string.format(
                            '{"name":%s,"hp":%d,"st":"%s"}', js(nameOf(other)),
                            math.max(
                                0,
                                math.ceil(
                                    p.status == "down" and p.bleed
                                        or p.status == "dead" and 0
                                        or getPlayerHealth(other)
                                        or 0
                                )
                            ), p.status
                        )
                    end
                end
                table.sort(list)
                send(id, s, "team", "team([" .. table.concat(list, ",") .. "])")
                local a, b = stepGoal()
                local left = run.holdAt
                    and run.state ~= "won"
                    and run.state ~= "wiped"
                    and math.max(0, math.ceil((run.holdAt - t) / 1000))
                    or -1
                if a then
                    send(
                        id, s, "goal",
                        string.format(
                            "goal(%s,%s,%d,%d,%s,%d,%d)", js(a), js(b), left, run.holdFor or 0,
                            js(run.step.until_ or ""), run.step.number, def.count
                        )
                    )
                end
                if s.status == "dead" and (not players[s.watching] or players[s.watching].status ~= "up") then
                    watch(id)
                end
            end
        end)
    end

    -- Damage
    local lastBlood = 0

    local function pathClear(shooter, victim)
        local x, y, z = getPlayerCoordinates(shooter)
        local vx, vy, vz = getNPCCoordinates(victim)
        if not x or not vx then return false end
        for _, up in ipairs({ 0.2, 0.7 }) do
            if not raycastWorld(DIM, 0, x, y, z + 0.6, vx, vy, vz + up, { mask = WALLS }) then return true end
        end
        return false
    end

    -- An X in the world where a bullet went in, for the one who fired it: white body, yellow head, red killed.
    local HIT_COLOR, HIT_MS = { 0xFFFFFFFF, 0xF0C040FF, 0xFF2A1AFF }, { 350, 350, 700 }
    local crosses = {}
    function m.bullet(id, victimId, x, y, z)
        players[id].bullet = { victim = victimId, x = x, y = y, z = z, at = now() }
    end

    function showHit(id, victimId, kind)
        local s, t = players[id], now()
        local c = s.cross
        -- the pellets of one shell, or the hit that then turns out to kill: one X, showing the best of them
        if c and c.label and c.victim == victimId and t - c.at < 60 then
            if kind > c.kind then
                c.kind, c.till = kind, t + HIT_MS[kind]
                updatePlayerLabel(id, c.label, HIT_COLOR[kind], "X")
            end
            return
        end
        local b = s.bullet
        local x, y, z
        if b and b.victim == victimId and t - b.at < 250 then
            x, y, z = b.x, b.y, b.z
        else
            x, y, z = getNPCCoordinates(victimId)
            if not x then return end
            z = z + (kind == 2 and 0.7 or 0.3)
        end
        local px, py = getPlayerCoordinates(id)
        -- the client hangs the text under its point: a little higher, more so far away, puts the middle of the X on it
        if px then
            z = z + 0.01 * math.sqrt((px - x)^2 + (py - y)^2)
        end
        local label = createPlayerLabel(id, "X", HIT_COLOR[kind], x, y, z, 300, INVALID_PLAYER, INVALID_VEHICLE, false)
        if not label or label == INVALID_LABEL then return end
        s.cross = { id = id, label = label, victim = victimId, kind = kind, at = t, till = t + HIT_MS[kind] }
        crosses[#crosses + 1] = s.cross
    end

    --- Takes the X's away whose time is over; with an id all of that player's, unless the player is gone.
    local function clearHits(t, id, gone)
        for i = #crosses, 1, -1 do
            local c = crosses[i]
            if (id and c.id == id) or (not id and t >= c.till) then
                if not gone then
                    removePlayerLabel(c.id, c.label)
                end
                c.label = nil
                table.remove(crosses, i)
            end
        end
    end

    m.clearHits = clearHits

    function m.zombieHurt(victimId, attackerType, attackerId, weaponId, bodyPart, amount)
        if weaponId == 51 then return amount end -- pipe bombs and bloaters
        local s = players[attackerId]
        if attackerType ~= ENTITY_PLAYER or not s or s.status ~= "up" or not pathClear(attackerId, victimId) then
            return false
        end
        local z, t = horde.members[victimId], now()
        z.awake = true
        if t - lastBlood > 90 then
            lastBlood = t
            local x, y, zz = getNPCCoordinates(victimId)
            playEffectOnce(FX_BLOOD, x, y, zz + (bodyPart == HEAD and 0.7 or 0.3), 400, DIM, 0)
        end
        local held = heldGun(s, weaponId)
        local power = held and Loot.quality[held.q].power or 1
        z.shot = { by = attackerId, at = t }
        showHit(attackerId, victimId, bodyPart == HEAD and 2 or 1)
        if z.special then return math.min(1000, amount * 1.6 * power * (bodyPart == HEAD and 2.5 or 1) / z.tough) end
        return bodyPart == HEAD and 1000 or math.min(1000, amount * 1.6 * power)
    end

    --- The page's call for a hit taken: which side it came from, as the player looks, and how hard it was.
    function m.hurtCode(id, amount)
        local by = players[id] and players[id].hurtBy
        local x, y = getPlayerCoordinates(id)
        local fx, fy = getPlayerCameraDirection(id)
        local ax, ay
        if by and now() - by.at < 1000 and horde.members[by.id] then
            ax, ay = getNPCCoordinates(by.id)
        end
        if not x or not fx or not ax then return string.format("hurt(null,%d)", math.ceil(amount or 10)) end
        return string.format(
            "hurt(%d,%d)", math.floor(math.deg(math.atan(ax - x, ay - y) - math.atan(fx, fy)) % 360),
            math.ceil(amount or 10)
        )
    end

    function m.survivorHurt(victimId, attackerType, amount, attackerId)
        local s = players[victimId]
        if not s or not s.ready or attackerType == ENTITY_PLAYER or run.state == "won" or run.state == "wiped" then
            return false
        end
        if admin.safe(s) then return false end
        if s.status ~= "up" then return false end -- the dead lose interest in someone lying down
        s.hurtBy = attackerType == ENTITY_NPC and { id = attackerId, at = now() } or nil
        if s.use and s.use.key == "heal" then
            stopUse(victimId)
        end
        loot.close(victimId, true)
        if (getPlayerHealth(victimId) or 0) - amount < 1 then
            page(victimId, HUD, m.hurtCode(victimId, amount))
            goDown(victimId)
            return false
        end
        return true
    end

    function m.bleeds(id)
        local t, s = now(), players[id]
        if t - (s.bled or 0) > 300 then
            s.bled = t
            local x, y, z = getPlayerCoordinates(id)
            if x then
                playEffectOnce(FX_BLOOD, x, y, z + 0.4, 350, DIM, 0)
            end
        end
    end

    local lastNoise = {}

    function m.shot(id, weaponId)
        if Catalog.isWeapon("silenced", weaponId) then return end
        local t = now()
        if t - (lastNoise[id] or 0) > 700 then
            lastNoise[id] = t
            local x, y = getPlayerCoordinates(id)
            if x then
                horde.wake(x, y)
            end
        end
    end

    function m.torch(id)
        local s = players[id]
        if s.light then
            sound(id, "reveal", 0.5)
            s.torch = s.torch == false
            setWorldLightEnabled(s.light, s.torch)
        end
    end

    -- Building it up
    m.floor = function(x, y)
        local k = nav.at(O.x + x, O.y + y)
        return k and nav.nodes[k].z - O.z or 0
    end

    local function build()
        setDimensionEnvironmentSettings(DIM, def.night or NIGHT)
        placed = Maps.place(def, DIM)
        for _, p in ipairs(def.parts) do
            parts[p.key] = putObject(modelIds[p.model], p.x, p.y, p.z, p.turn, p.far)
        end
        nav = Nav.load(Map)
        Map.toEnd = Map.toEnd or nav.flow({ assert(nav.at(O.x + Map.places.finish.x, O.y + Map.places.finish.y)) })
        toEnd = Map.toEnd
        radar = Radar.create({ nav = nav, data = Map, dimension = DIM, origin = O })
        loot = Loot.create({
            players = players,
            dimension = DIM,
            origin = O,
            spot = spot,
            toast = toast,
            sound = sound,
            stopSound = hush,
            moves = Moves,
            page = function(id, code) page(id, HUD, code) end,
            use = useItem,
            takeGun = takeGun,
            look = function(id, kind)
                local _, picture = look(id, kind)
                return picture
            end,
            earn = function(id, coins) earn(id, coins, 0) end,
            floor = m.floor,
            notes = def.notes,
            focus = function(id, on)
                setWebViewFocus(id, HUD, on, on, false)
                togglePlayerCursor(id, on)
                g.pad(id, not on)
            end,
        })
        horde = Horde.create(nav, DIM, function() return survivors(true) end, {
            downed = function()
                local list = {}
                for _, t in ipairs(survivors()) do
                    if players[t.id].status == "down" then
                        list[#list + 1] = t
                    end
                end
                return list
            end,
            killed = function(killer, z)
                local rare = z.skin == Catalog.RARE
                earn(killer, z.coins or rare and COINS.rare or COINS.kill, 1)
                if players[killer] then
                    -- only for a bullet that kills, not for a pipe bomb
                    local shot = z.shot
                    if shot and shot.by == killer and now() - shot.at < 400 then
                        showHit(killer, z.id, 3)
                    end
                    if rare then
                        toast(killer, "Pumpkin head! +" .. COINS.rare .. " coins")
                    end
                    if z.special then
                        tell(nameOf(killer) .. " killed the " .. z.special .. "! +" .. z.coins .. " coins")
                    end
                end
            end,
            sound = soundAt,
            pin = function(target)
                local s = players[target]
                if not s or s.status ~= "up" or s.pinned or admin.safe(s) then return false end
                stopUse(target)
                loot.close(target, true)
                s.pinned, s.struggle = true, 0
                setPlayerControllable(target, false)
                Moves.chain(target, "fall", 600, "down")
                sound(target, "sting", 0.9)
                page(target, HUD, "pinned(true)")
                each(function(id)
                    if id ~= target then
                        toast(id, "A stalker has " .. nameOf(target) .. "!")
                    end
                end)
                return true
            end,
            free = function(target) release(target) end,
            smash = function(target, dx, dy)
                local s = players[target]
                if not s or s.status ~= "up" or admin.safe(s) then return end
                Moves.play(target, "knocked")
                setPlayerVelocity(target, dx * 0.35, dy * 0.35, 0.12)
                page(target, HUD, "shake()")
            end,
            burst = function(x, y, z)
                playEffectOnce(FX_EXPLOSION_SMALL, x, y, z, 900, DIM, 0)
                playEffectOnce(FX_SMOKE_LARGE, x, y, z - 0.5, 5000, DIM, 0)
                soundAt("burst", x, y, 60, 1)
                local hit = false
                for _, t in ipairs(survivors(true)) do
                    if (t.x - x)^2 + (t.y - y)^2 < 25 then
                        hit = true
                        page(t.id, HUD, "slime()")
                        applyEntityDamage(ENTITY_PLAYER, t.id, 10 * horde.damage, ENTITY_WORLD, -1, 0, 3)
                    end
                end
                if hit then
                    horde.rush(8, 18, 50)
                    tell("The smell draws them in!")
                end
            end,
            scream = function()
                horde.rush(14, 18, 55)
                sounds("horde", 0.9)
                tell("The screamer called a horde!")
            end,
        })
        director = Director.create(horde, toEnd, function(what)
            if what == "horde" then
                sounds("horde", 1)
                tell("They heard you. A horde is coming.")
            elseif what == "brute" then
                radio("brute")
            elseif what == "half" then
                radio("half")
            elseif what == "stalker" then
                tell("Something fast is watching you.")
            end
        end)
        for _, f in ipairs(Map.fires) do
            for i, kind in ipairs(f.size > 1.05 and { FX_FIRE_MEDIUM, FX_SMOKE } or { FX_FIRE }) do
                local e = createEffect(kind, O.x + f.x, O.y + f.y, O.z + f.z + (i == 2 and 0.9 or 0), DIM, 0)
                if e and e >= 0 then
                    setEffectDrawDistance(e, i == 2 and 90 or 75)
                    playEffect(e)
                    effects[#effects + 1] = e
                end
            end
        end
        for _, p in ipairs(def.refill) do
            putObject(modelIds.cw_ammo, p.x, p.y, p.z, 20)
            labels[#labels + 1] = createWorldLabel("Ammo", 0xC6D46AFF, O.x + p.x, O.y + p.y, O.z + 1.1, 9, DIM, true)
        end
        voice = createVoiceChannel("Team radio")
        assert(isVoiceChannelValid(voice), "Could not open the voice channel")
        setVoiceChannelMode(voice, VOICE_MODE.RADIO)
        setVoiceChannelQuality(voice, VOICE_QUALITY.HIGH)
    end

    --- The game is over and everyone is out: nothing of it stays.
    function m.close()
        horde.clear()
        loot.clear()
        radar.clear()
        for _, k in pairs(marks) do
            if k.label then
                removeWorldLabel(k.label)
            end
        end
        for _, b in ipairs(bombs) do
            if isWorldObjectValid(b.object) then
                removeWorldObject(b.object)
            end
            destroyWorldLight(b.light)
        end
        if run.smoke then
            destroyEffect(run.smoke)
        end
        for _, o in ipairs(things) do
            if isWorldObjectValid(o) then
                removeWorldObject(o)
            end
        end
        for _, e in ipairs(effects) do
            if isValidEffect(e) then
                destroyEffect(e)
            end
        end
        for _, l in ipairs(labels) do
            removeWorldLabel(l)
        end
        placed:destroy()
        destroyVoiceChannel(voice)
        resetDimensionEnvironmentSettings(DIM)
        run.state, m.closed = "idle", true
    end

    m.run = function() return run end
    m.spot = spot
    m.near = near
    m.inside = inside
    m.inFinish = inFinish
    m.survivors = survivors
    m.each = each
    m.tell = tell
    m.sound = sound
    m.sounds = sounds
    m.soundAt = soundAt
    m.radio = radio
    m.hush = hush
    m.toast = toast
    m.players = players
    m.takeGun = takeGun
    m.give = give
    m.standUp = standUp
    m.goDown = goDown
    m.die = die
    m.putAt = putAt
    m.reset = reset
    m.win = win
    m.checkpoint = checkpoint
    m.pressUse = pressUse
    m.useItem = useItem
    m.openBag = openBag
    m.now = now
    m.page = page
    build()
    m.nav = nav
    m.horde = horde
    m.director = director
    m.loot = loot
    m.parts = parts
    m.voice = voice
    return m
end

return Match
