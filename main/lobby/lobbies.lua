-- Lobbies made by players. Whoever makes one is its host: map, difficulty, size, who may see it, who has to go, and
-- when it starts. Everything a page asks for is checked here. A lobby stays together after a game; it is gone when the
-- last one leaves.
local Maps = require("maps.maps")
local Director = require("game.director")
local Lobbies = { MAX_GAMES = 8, SIZE = 4 }
local LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ"

local clean = require("core.text").name

--- ctx: players, nameOf(id), toast(id, text), changed(), deploy(id, room), home(id) out of the game, back to the page,
--- begin(room) makes room.match or returns why not, now().
function Lobbies.create(ctx)
    local self, players, rooms, serial = { rooms = {} }, ctx.players, nil, 0
    rooms = self.rooms -- in the order they were made
    local function who(id) return ctx.nameOf(id):lower() end

    local function find(id)
        for _, r in ipairs(rooms) do
            if r.id == id then return r end
        end
    end

    local function byCode(code)
        for _, r in ipairs(rooms) do
            if r.code == code then return r end
        end
    end

    local function newCode()
        local code
        repeat
            code = ""
            for _ = 1, 4 do
                local i = math.random(#LETTERS)
                code = code .. LETTERS:sub(i, i)
            end
        until not byCode(code)
        return code
    end

    local function say(room, text, except)
        for _, id in ipairs(room.members) do
            if id ~= except then
                ctx.toast(id, text)
            end
        end
    end

    self.say = say

    --- Why someone can't come in, or nil.
    local function closed(room, id, invited)
        if room.barred[who(id)] then return "The host removed you from that lobby." end
        if #room.members >= room.size then return "That lobby is full." end
        if room.private and not invited then return "That lobby is private. Ask for its code." end
        if room.match and not room.late then return "They are playing and nobody can join until they are back." end
    end

    self.closed = closed

    local function enter(id, room)
        room.members[#room.members + 1] = id
        players[id].room, players[id].set = room, nil
        say(room, ctx.nameOf(id) .. " joined.", id)
        ctx.changed()
    end

    --- Takes someone out of their lobby, and out of its game.
    function self.quit(id, why)
        local s = players[id]
        local room = s and s.room
        if not room then return end
        if s.out then
            ctx.home(id)
        end
        s.room, s.set = nil, nil
        for i, m in ipairs(room.members) do
            if m == id then
                table.remove(room.members, i)
                break
            end
        end
        if not room.members[1] then
            for i, r in ipairs(rooms) do
                if r == room then
                    table.remove(rooms, i)
                    break
                end
            end
        else
            say(room, why or ctx.nameOf(id) .. " left.")
            if room.host == id then
                room.host = room.members[1]
                players[room.host].set = nil
                say(room, ctx.nameOf(room.host) .. " is the host now.")
            end
        end
        ctx.changed()
    end

    local A = {} -- anyone

    function A.create(id, name, private)
        if players[id].room then return "Leave your lobby first." end
        serial = serial + 1
        local room = {
            id = serial, code = newCode(), name = clean(name, 28) or ctx.nameOf(id) .. "'s lobby", host = id,
            members = {}, map = Maps.order[1], level = "normal", size = Lobbies.SIZE, private = private == true,
            late = true, barred = {},
        }
        rooms[#rooms + 1] = room
        enter(id, room)
    end

    function A.join(id, which)
        local s = players[id]
        if s.room then return "Leave your lobby first." end
        if type(which) == "string" then
            local t = ctx.now()
            if (s.wrong or 0) >= 5 and t < s.waitTill then return "Too many wrong codes. Wait half a minute." end
            local room = byCode(which:upper():gsub("%s", ""))
            if not room then
                s.wrong = ((s.wrong or 0) >= 5 and 0 or s.wrong or 0) + 1
                s.waitTill = t + 30000
                return "No lobby has that code."
            end
            s.wrong = nil
            local why = closed(room, id, true)
            if why then return why end
            return enter(id, room)
        end
        local room = type(which) == "number" and find(which)
        if not room then return "That lobby is gone." end
        local why = closed(room, id)
        if why then return why end
        enter(id, room)
    end

    --- The fullest open lobby, one that is still waiting first; or a new one.
    function A.quick(id)
        if players[id].room then return "Leave your lobby first." end
        local best, score
        for _, r in ipairs(rooms) do
            if not closed(r, id) then
                local v = #r.members + (r.match and 0 or 10)
                if not best or v > score then
                    best, score = r, v
                end
            end
        end
        if best then return enter(id, best) end
        return A.create(id)
    end

    function A.quit(id) self.quit(id) end

    function A.ready(id)
        local s = players[id]
        if not s.room or s.room.host == id then return end
        s.set = not s.set or nil
        ctx.changed()
    end

    --- Into the game that is already going on.
    function A.play(id)
        local room = players[id].room
        if not room then return end
        if not room.match or room.match.closed then return "The game has not started." end
        if room.match.run().state == "won" then return "That game just ended." end
        ctx.deploy(id, room)
        ctx.changed()
    end

    local H = {} -- the host, on their own lobby

    function H.name(room, id, name)
        name = clean(name, 28)
        if not name then return "Type a name." end
        room.name = name
    end

    local function waiting(fn)
        return function(room, ...)
            if room.match then return "You can change that when the game is over." end
            return fn(room, ...)
        end
    end

    H.map = waiting(function(room, id, key)
        if type(key) ~= "string" or not Maps[key] or not Maps[key].list then return "Choose a map." end
        if room.map ~= key then
            room.map = key
            say(room, "Map: " .. Maps[key].name, id)
        end
    end)
    H.level = waiting(function(room, id, key)
        local l = type(key) == "string" and Director.LEVELS[key]
        if not l then return "Choose a difficulty." end
        if room.level ~= key then
            room.level = key
            say(room, "Difficulty: " .. l.name, id)
        end
    end)

    function H.size(room, _, n)
        n = type(n) == "number" and math.tointeger(n)
        if not n or n < 1 or n > Lobbies.SIZE then return "1 to " .. Lobbies.SIZE .. " survivors." end
        if n < #room.members then return "There are " .. #room.members .. " of you already." end
        room.size = n
    end

    function H.private(room, _, on) room.private = on == true end
    function H.late(room, _, on) room.late = on == true end
    function H.code(room) room.code = newCode() end

    local function member(room, id, other)
        other = type(other) == "number" and math.tointeger(other)
        if other and other ~= id and players[other] and players[other].room == room then return other end
    end

    function H.kick(room, id, other)
        other = member(room, id, other)
        if not other then return "They are gone." end
        local name = ctx.nameOf(other)
        room.barred[who(other)] = true
        self.quit(other, name .. " was removed by the host.")
        ctx.toast(other, "The host removed you from the lobby.")
    end

    function H.host(room, id, other)
        other = member(room, id, other)
        if not other then return "They are gone." end
        room.host = other
        players[other].set = nil
        say(room, ctx.nameOf(other) .. " is the host now.")
    end

    H.start = waiting(function(room, id)
        for _, m in ipairs(room.members) do
            if m ~= id and not players[m].set then return ctx.nameOf(m) .. " is not ready yet." end
        end
        local why = ctx.begin(room)
        if why then return why end
        for _, m in ipairs({ table.unpack(room.members) }) do
            ctx.deploy(m, room)
        end
    end)

    function self.act(id, what, a, b)
        local s = players[id]
        if not s or not s.entered or s.leaving or type(what) ~= "string" then return end
        if A[what] then
            local why = A[what](id, a, b)
            if why then
                ctx.toast(id, why)
            end
        elseif H[what] then
            local room = s.room
            if not room then return end
            if room.host ~= id then return ctx.toast(id, "Only the host can do that.") end
            local why = H[what](room, id, a, b)
            if why then
                ctx.toast(id, why)
            end
            ctx.changed()
        end
    end

    --- The game of a lobby is over: everyone gets ready anew.
    function self.over(room)
        room.match = nil
        for _, id in ipairs(room.members) do
            players[id].set = nil
        end
        ctx.changed()
    end

    return self
end

return Lobbies
