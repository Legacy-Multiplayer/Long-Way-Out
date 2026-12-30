-- What survivors wear: objects, effects and guns fixed to a bone. In a match everyone sees them; in the lobby the
-- fitting room (a copy of the safe house in a dimension of the player's own) shows them live while the page moves them.
local Catalog = require("shop.catalog")
local Wearables = require("shop.wearables")
local Wardrobe = { SLOTS = 6 }
local STAGE = { x = -102.5, y = -54 } -- the open middle of the safe house, 5 m clear all round
local DIMENSION = 820 -- plus the player's ID
local REACH = 0.8 -- metres from the joint
local AHEAD = 4 -- metres from the camera to the thing it follows
local SIZE = { 0.25, 2.5 } -- times the starting size
local bones = {}
for _, b in ipairs(Wearables.bones) do
    bones[b.id] = b
end

local function number(v, lo, hi) return type(v) == "number" and v == v and math.max(lo, math.min(hi, v)) or nil end

local function angle(v)
    v = number(v, -1e6, 1e6)
    return v and (v + 180) % 360 - 180
end

--- A checked place, or nil when anything in it makes no sense.
function Wardrobe.place(key, bone, x, y, z, rx, ry, rz, size)
    local w = Catalog.wearable(key)
    if not w or not bones[bone] then return nil end
    local t = {
        bone = math.tointeger(bone), x = number(x, -REACH, REACH), y = number(y, -REACH, REACH),
        z = number(z, -REACH, REACH), rx = angle(rx), ry = angle(ry), rz = angle(rz),
        size = number(size, math.max(w.size * SIZE[1], w.fx and 0.1 or 0), w.size * SIZE[2]),
    } -- effects stop at 0.1
    if t.x and t.y and t.z and t.rx and t.ry and t.rz and t.size then return t end
end

function Wardrobe.start(key)
    local w = Catalog.wearable(key)
    return w and Wardrobe.place(key, w.bone, w.x, w.y, w.z, w.rx, w.ry, w.rz, w.size)
end

function Wardrobe.create(ctx)
    local self, players, O = {}, ctx.players, ctx.origin

    local function remove(thing)
        if thing.object and isWorldObjectValid(thing.object) then
            removeWorldObject(thing.object)
        end
        if thing.effect and isValidEffect(thing.effect) then
            destroyEffect(thing.effect)
        end
    end

    local function fix(id, thing, t)
        if thing.object then
            attachWorldObjectToPlayer(thing.object, id, t.x, t.y, t.z, t.rx, t.ry, t.rz, t.bone)
            if thing.size ~= t.size then
                setWorldObjectScale(thing.object, t.size)
            end
        else
            attachEffectToPlayer(thing.effect, id, t.x, t.y, t.z, t.bone)
            setEffectRotation(thing.effect, t.rx, t.ry, t.rz)
            if thing.size ~= t.size then
                setEffectScale(thing.effect, t.size)
            end
        end
        thing.size = t.size
    end

    local function put(id, key, t)
        local s, w = players[id], Catalog.wearable(key)
        local x, y, z = getPlayerCoordinates(id)
        if not x then return end
        local thing, dimension = {}, getPlayerDimension(id)
        if w.fx then
            local e = createEffect(w.fx, x, y, z, dimension, 0)
            if not e or e < 0 then return end
            setEffectDrawDistance(e, 60)
            thing.effect = e
        else
            local o = createWorldObject(w.model, x, y, z, 0, 0, 0, 60, dimension)
            if not isWorldObjectValid(o) then return end
            thing.object = o
        end
        s.worn[key] = thing
        fix(id, thing, t)
        if thing.effect then
            playEffect(thing.effect)
        end
    end

    function self.undress(id)
        local s = players[id]
        for _, thing in pairs(s and s.worn or {}) do
            remove(thing)
        end
        if s then
            s.worn = nil
        end
    end

    function self.dress(id)
        local s = players[id]
        self.undress(id)
        if not s or not s.account then return end
        s.worn = {}
        for key, t in pairs(s.account.worn) do
            put(id, key, t)
        end
    end

    -- The fitting room
    local function line(key, t)
        return string.format(
            '{"key":"%s","bone":%d,"p":[%.3f,%.3f,%.3f],"r":[%.1f,%.1f,%.1f],"size":%.4f,"base":%.4f}', key, t.bone,
            t.x, t.y, t.z, t.rx, t.ry, t.rz, t.size, Catalog.wearable(key).size
        )
    end

    local function show(id)
        local list = {}
        for key, t in pairs(players[id].account.worn) do
            list[#list + 1] = line(key, t)
        end
        table.sort(list)
        ctx.page(id, "worn([" .. table.concat(list, ",") .. "])")
    end

    local BONES = {}
    for i, b in ipairs(Wearables.bones) do
        BONES[i] = string.format(
            '{"id":%d,"name":"%s","part":"%s","at":[%s],"axes":[%s]}', b.id, b.name, b.part, table.concat(b.at, ","),
            table.concat(b.axes, ",")
        )
    end

    --- The page's camera: turn around the survivor, up or down, distance, and the height it looks at.
    function self.look(id, yaw, pitch, distance, height)
        local s = players[id]
        yaw, pitch, distance, height = angle(yaw), number(pitch, -20, 60), number(distance, 0.8, 3.2), number(
            height, -1, 1
        )
        if not s or not s.fitting or not (yaw and pitch and distance and height) then return end
        local a, b = math.rad(yaw), math.rad(pitch)
        local fx, fy = -math.sin(a), -math.cos(a) -- where the camera looks; yaw 0 is face to face
        local shift = distance * 0.34 -- leaves the right side of the screen to the page
        local tx, ty, tz = O.x + STAGE.x + fy * shift, O.y + STAGE.y - fx * shift, O.z + 1.13 + height
        local c = {
            tx - fx * math.cos(b) * distance, ty - fy * math.cos(b) * distance,
            math.max(O.z + 0.3, math.min(O.z + 3.2, tz + math.sin(b) * distance)), tx, ty, tz,
        }
        -- Camera calls restart the client's camera each time, which shows as jumping. So the camera follows a hidden
        -- speck on its line of sight instead: moving the speck glides the camera from wherever it is, on every frame.
        local dx, dy, dz = c[4] - c[1], c[5] - c[2], c[6] - c[3]
        local n = math.sqrt(dx * dx + dy * dy + dz * dz)
        dx, dy, dz = dx / n, dy / n, dz / n
        local x, y, z = c[1] + dx * AHEAD, c[2] + dy * AHEAD, c[3] + dz * AHEAD
        local rx, rz = math.deg(math.asin(dz)), math.deg(math.atan(-dx, dy))
        local speck = s.fitting.speck
        if speck then
            setWorldObjectCoordinates(speck, x, y, z)
            setWorldObjectOrientation(speck, rx, 0, rz)
            return
        end
        speck = createWorldObject(1598, x, y, z, rx, 0, rz, 200, DIMENSION + id)
        if not isWorldObjectValid(speck) then return end
        setWorldObjectScale(speck, 0.01)
        s.fitting.speck = speck
        s.fitting.parts[#s.fitting.parts + 1] = speck
        setPlayerCameraController(id, {
            mode = CAMERA_CONTROLLER_FOLLOW, entityType = CAMERA_ENTITY_OBJECT, entityId = speck, x = 0, y = -AHEAD,
            z = 0, targetX = 0, targetY = 0, targetZ = 0, smoothness = 13, fieldOfView = 70, collision = false,
        })
    end

    function self.open(id, key)
        local s = players[id]
        if not s or not s.entered or s.out or s.fitting then return end
        if not s.account then return ctx.toast(id, "Log in to customize your character.") end
        local dimension = DIMENSION + id
        s.fitting = { parts = {}, lights = {} }
        setDimensionEnvironmentSettings(dimension, {
            sceneBrightness = 1, ambientBrightness = 0.8, entityAmbientBrightness = 1.5, directionalBrightness = 0.4,
            ambientColor = 0x9A9484FF, skyColor = 0x060A12FF, farClip = 120, fogStart = 60,
        })
        for _, name in ipairs({ "cw_safe_a", "cw_safe_a_in" }) do
            s.fitting.parts[#s.fitting.parts + 1] = createWorldObject(
                ctx.models[name], O.x, O.y, O.z, 0, 0, 0, 200, dimension
            )
        end
        for _, l in ipairs({ { -1.6, 2.2, 0xFFE9CCFF, 6 }, { 1.8, -2.2, 0xBFD4FFFF, 6 } }) do
            local light = createWorldLight(
                LIGHT_POINT, O.x + STAGE.x + l[1], O.y + STAGE.y + l[2], O.z + 2.6, l[3], l[4], dimension, 0
            )
            if light and light >= 0 then
                s.fitting.lights[#s.fitting.lights + 1] = light
            end
        end
        setPlayerDimension(id, dimension)
        setPlayerCoordinates(id, O.x + STAGE.x, O.y + STAGE.y, O.z + 1.13)
        setPlayerHeading(id, 0)
        self.look(id, 20, 6, 2.6, 0)
        self.dress(id)
        ctx.page(
            id,
            string.format(
                'fit({"slots":%d,"bones":[%s],"pick":%s})', Wardrobe.SLOTS, table.concat(BONES, ","),
                type(key) == "string" and Catalog.wearable(key) and '"' .. key .. '"' or "null"
            )
        )
        show(id)
    end

    --- Leaves the fitting room and saves; the caller moves the player on.
    function self.close(id)
        local s = players[id]
        if not s or not s.fitting then return false end
        for _, o in ipairs(s.fitting.parts) do
            if isWorldObjectValid(o) then
                removeWorldObject(o)
            end
        end
        for _, l in ipairs(s.fitting.lights) do
            destroyWorldLight(l)
        end
        s.fitting = nil
        self.undress(id)
        resetDimensionEnvironmentSettings(DIMENSION + id)
        resetPlayerCameraController(id)
        resetPlayerCamera(id)
        ctx.accounts.saveWorn(s.account)
        ctx.page(id, "unfit()")
        return true
    end

    --- Shows something on the survivor that isn't theirs yet; nothing is saved. Without a key it goes away.
    function self.try(id, key)
        local s = players[id]
        if not s or not s.fitting then return end
        local old = s.fitting.trying
        s.fitting.trying = nil
        if old and s.worn[old] and not s.account.worn[old] then
            remove(s.worn[old])
            s.worn[old] = nil
        end
        local t = type(key) == "string" and not s.account.worn[key] and Wardrobe.start(key)
        if not t then return end
        s.fitting.trying = key
        put(id, key, t)
        ctx.page(id, "trial(" .. line(key, t) .. ")")
    end

    function self.wear(id, key, on)
        local s = players[id]
        if not s or not s.fitting or type(key) ~= "string" then return end
        local worn = s.account.worn
        self.try(id, nil)
        if on == true and not worn[key] then
            local n = 0
            for _ in pairs(worn) do
                n = n + 1
            end
            if n >= Wardrobe.SLOTS then
                return ctx.toast(id, "You can wear " .. Wardrobe.SLOTS .. " things. Take something off first.")
            end
            local t = Wardrobe.start(key)
            if not t or not ctx.accounts.wear(id, key, t) then return ctx.toast(id, "You don't own that yet.") end
            put(id, key, t)
        elseif on == false and worn[key] then
            ctx.accounts.wear(id, key, nil)
            if s.worn[key] then
                remove(s.worn[key])
                s.worn[key] = nil
            end
        end
        show(id)
    end

    function self.move(id, key, ...)
        local s = players[id]
        if not s or not s.fitting or type(key) ~= "string" or not s.account.worn[key] then return end
        local t = Wardrobe.place(key, ...)
        if not t then return end
        s.account.worn[key], s.account.wornChanged = t, true
        if s.worn[key] then
            fix(id, s.worn[key], t)
        end
    end

    return self
end

return Wardrobe
