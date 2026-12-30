-- Long Way Out: co-op survivors against the dead. Players make lobbies (lobby/lobbies.lua) on one page; each lobby
-- plays its own game (game/match.lua) on one of the maps (maps/), several side by side. This file ties pages, accounts,
-- lobbies and games together.

local Mobile = require("Mobile")
local Text = require("core.text")
local Catalog = require("shop.catalog")
local Accounts = require("core.accounts")
local Moves = require("game.moves")
local Wardrobe = require("shop.wardrobe")
local Wearables = require("shop.wearables")
local Admin = require("core.admin")
local Maps = require("maps.maps")
local Match = require("game.match")
local Radar = require("game.radar")
local Lobbies = require("lobby.lobbies")

local LOBBY, HUD, TOUCH = 1, 2, 4 -- 3 is the admin panel
local HOLD_DIMENSION, GAME_DIMENSION = 801, 703 -- games use this one and the next seven
local O = Maps.coldwater.data.origin -- all maps stand at the same place, in different dimensions
local START = Maps.coldwater.start

local players = {} -- playerId -> session
local modelIds, matches = {}, {} -- dimension -> the game in it
local tick, wardrobe, admin, lobbies, onHud
local function now() return getSystemTickCount() end
local js = Text.js

-- Phones: the HUD covers the whole screen, so it can't take touches while GTA's own controls are in use. The buttons
-- are a small page of their own that always can, placed between the radar, the gun, the microphone and GTA's buttons.
local PAD = { x = 0.47, y = 0.185, w = 0.385, h = 0.13 }
local PAD_CALLS = { prompt = true, me = true, state = true, pinned = true } -- HUD calls the buttons follow too

local function pad(id, on)
    local s = players[id]
    if not s or not s.pad then return end
    on = on and s.ready and not s.adminOpen and not s.padOver or false
    setWebViewVisible(id, TOUCH, on)
    setWebViewFocus(id, TOUCH, on, false, true)
    if on then
        togglePlayerCursor(id, false)
    end
end

local function page(id, view, code)
    local s = players[id]
    if not s or not ((view == LOBBY and s.lobby) or (view == HUD and s.hud)) then return end
    executeWebViewJS(id, view, code)
    if view ~= HUD or not s.pad then return end
    local call = code:match("^%a+")
    if PAD_CALLS[call] then
        s.pad[call] = code
        executeWebViewJS(id, TOUCH, code)
    elseif call == "begin" or call == "ended" or call == "wiped" or call == "won" then
        s.padOver = call == "wiped" or call == "won" -- those screens cover everything
        pad(id, not s.padOver)
    end
end

local function toast(id, text)
    local s = players[id]
    page(id, s and s.out and HUD or LOBBY, "toast(" .. js(text) .. ")")
end

local function nameOf(id)
    local s = players[id]
    return s and s.account and s.account.name or getPlayerName(id)
end

local function skinOf(id)
    local s = players[id]
    return s and s.disguise or Catalog.model(s and s.account and s.account.skin or Catalog.DEFAULT)
end

local function look(id, kind)
    local a = players[id].account
    return Catalog.weapon(kind, a and a.guns[kind])
end

-- Pages
local function roomJson(r, full)
    local list = {}
    if full then
        for i, m in ipairs(r.members) do
            local p = players[m]
            list[i] = string.format(
                '{"id":%d,"name":%s,"skin":"%s","host":%s,"ready":%s,"out":%s}', m, js(nameOf(m)),
                p.account and p.account.skin or Catalog.DEFAULT, tostring(r.host == m), tostring(p.set == true),
                tostring(p.out == true)
            )
        end
    end
    local goal = r.match and not r.match.closed and r.match.run().step
    return string.format(
        '{"id":%d,"name":%s,"host":%s,"n":%d,"size":%d,"map":"%s","level":"%s","private":%s,"late":%s,"code":"%s","running":%s,"goal":%s,"members":[%s]}',
        r.id, js(r.name), js(nameOf(r.host)), #r.members, r.size, r.map, r.level, tostring(r.private),
        tostring(r.late), full and r.code or "", tostring(r.match ~= nil), js(goal and goal.goal[1] or ""),
        table.concat(list, ",")
    )
end

local function lobbyState(id)
    local s = players[id]
    if not s or not s.entered or s.out then return end
    local list = {}
    if not s.room then
        for _, r in ipairs(lobbies.rooms) do
            if not r.private and not r.barred[nameOf(id):lower()] then
                list[#list + 1] = roomJson(r)
            end
        end
    end
    local a, n = s.account, 0
    for _ in pairs(players) do
        n = n + 1
    end
    page(
        id, LOBBY,
        string.format(
            'state({"me":%d,"online":%d,"coins":%d,"guest":%s,"room":%s,"rooms":[%s]})', id, n, a and a.coins or 0,
            tostring(a == nil), s.room and roomJson(s.room, true) or "null", table.concat(list, ",")
        )
    )
end

local function shopState(id)
    local s = players[id]
    local a = s and s.account
    if s and s.entered then
        page(
            id, LOBBY,
            "shop(" .. Catalog.json(a and a.owned or {}, a and a.skin or Catalog.DEFAULT, a and a.guns or {}) .. ")"
        )
    end
end

local function refresh(id)
    lobbyState(id)
    shopState(id)
end

local dirty = false

local function changed() dirty = true end -- sent with the next tick, once for all changes together

local function hideNativeHud(id, out)
    togglePlayerHud(id, HUD_ALL, true)
    togglePlayerHud(id, {
        [HUD_RADAR] = out, [HUD_HEALTH] = false, [HUD_ARMOUR] = false, [HUD_MONEY] = false, [HUD_WANTED] = false,
        [HUD_WEAPON] = false, [HUD_AMMO] = false, [HUD_CROSSHAIR] = out, [HUD_CHAT] = false,
    }) -- no chat box, and T opens nothing
end

local function showLobby(id)
    local s = players[id]
    if s.pad then
        destroyWebView(id, TOUCH)
        s.pad = nil
    end
    if s.hud then
        destroyWebView(id, HUD)
        s.hud, s.hudReady = nil, nil
    end
    if not s.lobby then
        s.lobby = createWebView(id, LOBBY, "asset://web/lobby.html", 0, 0, 1, 1, true, 20) and true or nil
    else
        setWebViewVisible(id, LOBBY, true)
        page(id, LOBBY, "pause(false)")
    end
    setWebViewFocus(id, LOBBY, true, true, false)
    togglePlayerCursor(id, true)
end

-- In and out of a game
--- Everything of a game is behind them: the lobby page, and nothing else.
local function hold(id)
    local s = players[id]
    if not wardrobe.close(id) then
        wardrobe.undress(id)
    end
    local dead = s.wasDead
    s.wasDead = nil
    if dead then
        setPlayerSpectating(id, false)
    end
    Moves.stop(id)
    removeFromChannel(id)
    clearPlayerWeapons(id)
    setPlayerDimension(id, HOLD_DIMENSION)
    setPlayerCoordinates(id, O.x + START.x, O.y + START.y, O.z + 1.15)
    setPlayerControllable(id, false)
    hideNativeHud(id, false)
    showLobby(id)
    if admin.role(id) then
        page(id, LOBBY, "admin(true)")
    end
    if s.entered then
        refresh(id)
    end
    changed()
end

--- Out of the game, back to the lobby they belong to.
local function home(id)
    local s = players[id]
    if not s or not s.match then return end
    s.match.remove(id)
    hold(id)
end

local function deploy(id, room)
    local s = players[id]
    if not s or not s.entered or s.out or s.leaving then return end
    wardrobe.close(id)
    setWebViewFocus(id, LOBBY, false, false)
    setWebViewVisible(id, LOBBY, false)
    page(id, LOBBY, "pause(true)")
    togglePlayerCursor(id, false)
    s.hud = createWebView(id, HUD, "asset://web/hud.html", 0, 0, 1, 1, true, 10) and true or nil
    if s.hud then
        setWebViewRenderSettings(id, HUD, { frameRate = 30 })
    end
    hideNativeHud(id, true)
    room.match.join(id, s)
end

local g = {
    page = page, toast = toast, nameOf = nameOf, skinOf = skinOf, look = look, models = modelIds, home = home,
    changed = changed, ended = changed, pad = pad,
}

--- Sets up a lobby's game; returns why it can't be.
local function begin(room)
    local dimension
    for d = GAME_DIMENSION, GAME_DIMENSION + Lobbies.MAX_GAMES - 1 do
        if not matches[d] then
            dimension = d
            break
        end
    end
    if not dimension then
        return "All " .. Lobbies.MAX_GAMES .. " games are taken right now. Try again in a few minutes."
    end
    room.match = Match.create(Maps[room.map], room.level, dimension, g)
    room.match.room, matches[dimension] = room, room.match
end

local function onTick()
    local t = now()
    for d, m in pairs(matches) do
        m.tick(t)
        if m.empty then
            matches[d] = nil
            m.close()
            lobbies.over(m.room)
        end
    end
    admin.tick()
    -- the answer "this is a phone" can come after the HUD
    for id, s in pairs(players) do
        if s.hudReady and not s.pad and Mobile.isPlayerMobile(id) then
            onHud(id)
        end
    end
    if dirty then
        dirty = false
        for id in pairs(players) do
            lobbyState(id)
        end
    end
end

-- Damage
addEventHandler("onEntityDamageRequest", function(victimType, victimId, attackerType, attackerId, weapon, bodyPart, amount)
    if victimType == ENTITY_NPC then
        for _, m in pairs(matches) do
            if m.horde.members[victimId] then
                return m.zombieHurt(victimId, attackerType, attackerId, weapon, bodyPart, amount)
            end
        end
    elseif victimType == ENTITY_PLAYER then
        local s = players[victimId]
        if s and s.match then return s.match.survivorHurt(victimId, attackerType, amount, attackerId) end
    end
    return false
end)

addEventHandler("onPlayerDamage", function(id, _, _, _, amount)
    local s = players[id]
    page(id, HUD, s and s.match and s.match.hurtCode(id, amount) or "hurt()")
    if s and s.match then
        s.match.bleeds(id)
    end
end)

addEventHandler("onPlayerShoot", function(id, weaponId)
    local s = players[id]
    if s and s.match then
        s.match.shot(id, weaponId)
    end
end)

-- a bullet that met a body, just before its damage is asked for: this is where it went in
addEventHandler("onPlayerShootPlayer", function(id, victimId, _, _, _, _, x, y, z)
    local s = players[id]
    if s and s.match then
        s.match.bullet(id, victimId, x, y, z)
    end
end)

-- a fall or anything else GTA decides on its own
addEventHandler("onPlayerDeath", function(id)
    local s = players[id]
    if not s then return end
    createTimer(function()
        if players[id] == s and getPlayerState(id) == PLAYER_STATE.WASTED then
            spawnPlayer(id)
        end
    end, 2500, false)
end)

-- Lobby events
local function entered(id, account)
    local s = players[id]
    s.entered, s.account = true, account
    local list = {}
    for i, key in ipairs(Maps.order) do
        local d = Maps[key]
        list[i] = string.format(
            '{"key":"%s","name":%s,"about":%s,"img":["%s"],"steps":%d,"pay":%.1f}', key, js(d.name), js(d.about),
            table.concat(d.pictures, '","'), d.count, d.pay or 1
        )
    end
    page(id, LOBBY, "entered(" .. js(nameOf(id)) .. ",[" .. table.concat(list, ",") .. "])")
    setPlayerModel(id, skinOf(id))
    admin.entered(id)
    refresh(id)
    changed()
end

local function onHello(id)
    local s = players[id]
    if not s or s.entered or s.asked or not admin.admit(id) then return end
    s.asked = true
    local name = getPlayerName(id)
    Accounts.lookup(id, name, function(ok, result)
        if players[id] ~= s then return end
        s.asked = nil
        if ok then
            s.exists = result
        end
        page(
            id, LOBBY, string.format("setup(%s,%s,%s)", js(name), tostring(ok and result), ok and "null" or js(result))
        )
    end)
end

local function onAuth(kind)
    return function(id, password)
        local s = players[id]
        if not s
            or s.entered
            or s.exists == nil
            or type(password) ~= "string"
            or (kind == "login") ~= s.exists
            or not admin.admit(id) then
            return
        end
        Accounts[kind](id, getPlayerName(id), password, function(ok, result)
            if players[id] ~= s then return end
            if ok then return entered(id, result) end
            if kind == "register" and result == "that name is taken" then
                s.exists = true
            end
            page(id, LOBBY, "failed(" .. js(result) .. ")")
        end)
    end
end

local function onBuy(id, key)
    local s = players[id]
    if not s or not s.entered or s.out or type(key) ~= "string" then return end
    Accounts.buy(id, key, function(_, text)
        if players[id] ~= s then return end
        toast(id, text)
        refresh(id)
    end)
end

local function onEquip(id, key)
    local s = players[id]
    if not s or not s.entered or s.out or type(key) ~= "string" then return end
    if not s.account then return toast(id, "Log in to use shop skins.") end
    if not Accounts.equip(id, key) then return toast(id, "You don't own that yet.") end
    setPlayerModel(id, skinOf(id))
    refresh(id)
    changed()
end

--- The HUD page finished loading: send it everything again.
function onHud(id)
    local s = players[id]
    if not s or not s.match then return end
    s.hudReady = true
    if not s.pad
        and Mobile.isPlayerMobile(id)
        and createWebView(id, TOUCH, "asset://web/touch.html", PAD.x, PAD.y, PAD.w, PAD.h, true, 12) then
        s.pad, s.padOver = {}, nil
        setWebViewVisible(id, TOUCH, false)
    end
    s.match.hud(id)
end

--- The touch buttons finished loading: tell them what they missed.
local function onPad(id)
    local s = players[id]
    for _, code in pairs(s and s.pad or {}) do
        executeWebViewJS(id, TOUCH, code)
    end
end

--- For what only makes sense in a game: calls it on the player's own.
local function inGame(fn)
    return function(id, ...)
        local s = players[id]
        if s and s.match then
            fn(s.match, id, ...)
        end
    end
end

local pressUse = inGame(function(m, id, down) m.pressUse(id, down == true) end)
local useItem = inGame(function(m, id, key) m.useItem(id, key) end)
local openBag = inGame(function(m, id) m.openBag(id) end)
local toggleTorch = inGame(function(m, id) m.torch(id) end)

-- Server events
addEventHandler("onMainScriptInit", function()
    math.randomseed(os.time())
    assert(loadWorldCollision(), "World collision data could not be loaded")
    local parts = Maps.register(modelIds)
    setWorldTime(0)
    setWorldWeather(9)
    setNameTagsVisible(false)
    setPlayerMarkersVisible(true) -- teammates on the radar; it is hidden outside a game
    Radar.setup(Maps)
    setScoreboardEnabled(-1, false)
    setVoiceActivation(VKEY_B)
    Accounts.open()
    wardrobe = Wardrobe.create({
        players = players, origin = O, models = modelIds, accounts = Accounts, toast = toast,
        page = function(id, code) page(id, LOBBY, code) end,
    })
    admin = Admin.create({
        players = players,
        origin = O,
        accounts = Accounts,
        moves = Moves,
        matches = matches,
        night = Match.NIGHT,
        now = now,
        nameOf = nameOf,
        skinOf = skinOf,
        toast = toast,
        spot = function(id)
            local x, y, z = getPlayerCoordinates(id)
            if x then return x - O.x, y - O.y, z - O.z end
        end,
        sound = function(id, name, volume) page(id, HUD, string.format('snd("%s",%.2f)', name, volume or 0.8)) end,
        hud = function(id, code) page(id, HUD, code) end,
        pages = function(id, code) page(id, players[id].out and HUD or LOBBY, code) end,
        refresh = refresh,
        leave = home,
        covered = function(id) pad(id, false) end,
        -- the page under the panel gets mouse and keys back
        refocus = function(id)
            local lobby = not players[id].out
            if lobby then
                setWebViewFocus(id, LOBBY, true, true, false)
            end
            togglePlayerCursor(id, lobby)
            pad(id, true)
        end,
    })
    g.wardrobe, g.admin = wardrobe, admin
    lobbies = Lobbies.create({
        players = players, nameOf = nameOf, toast = toast, changed = changed, deploy = deploy, home = home,
        begin = begin, now = now,
    })
    for _, page in ipairs({ "lobby", "hud", "touch", "admin" }) do
        for _, kind in ipairs({ ".html", ".css", ".js" }) do
            assert(registerAsset("web/" .. page .. kind, false) > 0, "missing page file " .. page .. kind)
        end
    end
    for _, name in ipairs({ "common.js", "phone.js" }) do
        assert(registerAsset("web/" .. name, false) > 0, "missing page file " .. name)
    end
    for _, item in ipairs(Catalog.skins) do
        registerAsset("web/icons/" .. item.key .. ".png", true)
    end
    for _, t in ipairs(Catalog.types) do
        registerAsset("web/icons/w_" .. t.key .. ".png", true)
    end
    for _, w in ipairs(Wearables.items) do
        registerAsset("web/icons/" .. w.key .. ".png", true)
    end
    for _, w in ipairs(Catalog.weapons) do
        registerAsset("web/icons/w_" .. w.key .. ".png", true)
    end
    for _, name in ipairs(require("core.sounds")) do
        assert(registerAsset("web/snd/" .. name .. ".ogg", false) > 0, "missing sound " .. name)
    end
    for _, key in ipairs(Maps.order) do
        for _, name in ipairs(Maps[key].pictures) do
            assert(registerAsset("web/img/" .. name .. ".jpg", false) > 0, "missing picture " .. name)
        end
    end
    local ok, problem = registerAnimationLibrary("undead", "anims/undead.ifp")
    assert(ok, problem)
    print(
        string.format(
            "[Long Way Out] %d of %d characters and weapon skins, %d maps with %d map parts.", Catalog.register(),
            #Catalog.skins + #Catalog.weapons + 21, #Maps.order, parts
        )
    )
    for name, handler in pairs({
        hello = onHello,
        login = onAuth("login"),
        register = onAuth("register"),
        buy = onBuy,
        equip = onEquip,
        room = function(id, ...) lobbies.act(id, ...) end,
        leave = home,
        hud = onHud,
        pad = onPad,
        use = pressUse,
        torch = toggleTorch,
        medkit = function(id) useItem(id, "medkit") end,
        pills = function(id) useItem(id, "pills") end,
        bomb = function(id) useItem(id, "bomb") end,
        bag = openBag,
        take = inGame(function(m, id, i) m.loot.take(id, i) end),
        drop = inGame(function(m, id, i) m.loot.drop(id, i) end),
        useslot = inGame(function(m, id, i) m.loot.useSlot(id, i) end),
        lootclose = inGame(function(m, id) m.loot.close(id) end),
        fit = function(id, key) wardrobe.open(id, key) end,
        unfit = function(id)
            if players[id] and players[id].fitting then
                hold(id)
            end
        end,
        wear = function(id, ...) wardrobe.wear(id, ...) end,
        place = function(id, ...) wardrobe.move(id, ...) end,
        look = function(id, ...) wardrobe.look(id, ...) end,
        try = function(id, key) wardrobe.try(id, key) end,
        volume = function(id, v)
            if players[id] and type(v) == "number" and v >= 0 and v <= 100 then
                players[id].volume = math.floor(v)
            end
        end,
        admin = function(id) admin.open(id) end,
        adminhello = function(id) admin.hello(id) end,
        ["do"] = function(id, ...)
            if players[id] then
                admin.act(id, ...)
            end
        end,
        guest = function(id)
            if players[id] and not players[id].entered and admin.admit(id, true) then
                entered(id, nil)
            end
        end,
    }) do
        addEvent("lwo:" .. name, true)
        addEventHandler("lwo:" .. name, handler)
    end
    tick = createTimer(onTick, 100, true)
    assert(tick, "Could not start the game timer")
end)

addEventHandler("onMainScriptExit", function()
    if tick then
        removeTimer(tick)
    end
    for _, m in pairs(matches) do
        m.close()
    end
    for id in pairs(players) do
        Accounts.disconnect(id)
    end
    Accounts.close()
end)

addEventHandler("onPlayerConnect", function(id)
    players[id] = {}
    Accounts.connect(id)
    togglePlayerHud(id, { [HUD_CHAT] = false })
    admin.connect(id)
    setScoreboardEnabled(id, false)
    for name, key in pairs({
        admin = VKEY_F2, lobby = VKEY_F3, use = VKEY_E, medkit = VKEY_H, pills = VKEY_X, torch = VKEY_L, bomb = VKEY_G,
        bag = VKEY_I,
    }) do
        bindPlayerAction(id, name, key, 10)
    end
    setPlayerSpawnData(id, 287, O.x + START.x, O.y + START.y, O.z + 1.15, 0, 0, 0, 0, 0, 0, 0)
    setPlayerDimension(id, HOLD_DIMENSION)
    spawnPlayer(id)
    changed()
end)

addEventHandler("onPlayerSpawn", function(id)
    local s = players[id]
    if not s then return end
    setPlayerCJMovementEnabled(id, false)
    setPlayerClockVisible(id, false)
    if s.match then return s.match.spawned(id, s) end
    setPlayerModel(id, skinOf(id))
    hold(id)
end)

addEventHandler("onPlayerAction", function(id, action, pressed)
    if action == "use" then
        pressUse(id, pressed)
    elseif pressed then
        if action == "lobby" then
            home(id)
        elseif action == "admin" then
            admin.open(id)
        elseif action == "torch" then
            toggleTorch(id)
        elseif action == "medkit" or action == "pills" or action == "bomb" then
            useItem(id, action)
        elseif action == "bag" then
            openBag(id)
        end
    end
end)

-- The team radio
local talking = {}

local function radioPages(m)
    if not m or m.closed then return end
    m.each(function(id, s)
        local list = {}
        for other in pairs(talking) do
            if m.players[other] then
                list[#list + 1] = string.format("[%s,%s]", js(nameOf(other)), tostring(other == id))
            end
        end
        table.sort(list)
        m.send(id, s, "talk", "talk([" .. table.concat(list, ",") .. "])")
    end)
end

addEventHandler("onPlayerVoiceStart", function(id)
    talking[id] = true
    radioPages(players[id] and players[id].match)
end)
addEventHandler("onPlayerVoiceStop", function(id)
    talking[id] = nil
    radioPages(players[id] and players[id].match)
end)

-- there is no chat: a modified client can't write to the others either
addEventHandler("onPlayerText", function() return false end)

addEventHandler("onPlayerCustomModelStateChange", function(id, modelId, status, problem)
    if status == MODEL.STATE_FAILED then
        print("[Long Way Out] model " .. modelId .. " failed for player " .. id .. ": " .. tostring(problem))
    end
end)

addEventHandler("onPlayerDisconnect", function(id)
    local s = players[id]
    if not s then return end
    local m = s.match
    if m then
        m.remove(id, true)
    end
    s.out = nil
    lobbies.quit(id)
    if not wardrobe.close(id) then
        wardrobe.undress(id)
    end
    Moves.forget(id)
    Accounts.disconnect(id)
    players[id], talking[id] = nil, nil
    radioPages(m)
    changed()
end)
