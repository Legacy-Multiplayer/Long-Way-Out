-- Accounts, coins and owned skins in SQLite (resources/data/longwayout.sqlite). Passwords arrive from the lobby
-- page only, are hashed with bcrypt and are never printed or stored as text. One session per account; five wrong
-- tries lock the player out for 60 s. Coins only change through purchases and earnings; purchases are written
-- as conditional SQL so a repeated request can never charge or pay twice.
local Catalog = require("shop.catalog")
local Wardrobe = require("shop.wardrobe")
local Accounts = {}
local PATH = "data/longwayout.sqlite"
local COST, TRIES, LOCK_S = 10, 5, 60
local db
local online = {} -- account id -> playerId
local sessions = {} -- playerId -> { token, tries, lockUntil, account, pending }

local SCHEMA = {
    [[CREATE TABLE IF NOT EXISTS accounts (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL UNIQUE COLLATE NOCASE,
        hash TEXT NOT NULL,
        coins INTEGER NOT NULL DEFAULT 0 CHECK (coins >= 0),
        skin TEXT NOT NULL DEFAULT 'army',
        kills INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        last_seen INTEGER NOT NULL
    )]],
    [[CREATE TABLE IF NOT EXISTS owned (
        account INTEGER NOT NULL,
        item TEXT NOT NULL,
        price INTEGER NOT NULL,
        bought_at INTEGER NOT NULL,
        PRIMARY KEY (account, item)
    )]],
    -- the weapon skin in use, one per gun type
    [[CREATE TABLE IF NOT EXISTS equipped (
        account INTEGER NOT NULL,
        type TEXT NOT NULL,
        item TEXT NOT NULL,
        PRIMARY KEY (account, type)
    )]],
    -- things worn on the body: the bone, the place in its own axes, and the size
    [[CREATE TABLE IF NOT EXISTS worn (
        account INTEGER NOT NULL,
        item TEXT NOT NULL,
        bone INTEGER NOT NULL,
        x REAL NOT NULL, y REAL NOT NULL, z REAL NOT NULL,
        rx REAL NOT NULL, ry REAL NOT NULL, rz REAL NOT NULL,
        size REAL NOT NULL,
        PRIMARY KEY (account, item)
    )]],
    "CREATE TABLE IF NOT EXISTS admins (account INTEGER PRIMARY KEY, by_name TEXT NOT NULL, at INTEGER NOT NULL)",
    -- until_at 0 has no end; ip is empty when only the name is banned
    [[CREATE TABLE IF NOT EXISTS bans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL COLLATE NOCASE,
        ip TEXT NOT NULL,
        reason TEXT NOT NULL,
        by_name TEXT NOT NULL,
        at INTEGER NOT NULL,
        until_at INTEGER NOT NULL
    )]],
    "CREATE TABLE IF NOT EXISTS admin_log (id INTEGER PRIMARY KEY AUTOINCREMENT, at INTEGER NOT NULL, who TEXT NOT NULL, what TEXT NOT NULL)",
}

local function report(what)
    return function(success, _, problem)
        if not success then
            print("[Long Way Out] database " .. what .. " failed: " .. tostring(problem))
        end
    end
end

function Accounts.open()
    local id, problem = openDatabase(PATH)
    assert(id, problem)
    db = id
    for _, sql in ipairs(SCHEMA) do
        assert(executeDatabase(db, sql, {}, report("setup")))
    end
end

function Accounts.close()
    if db then
        closeDatabase(db)
        db = nil
    end
end

local function validName(name)
    return type(name) == "string" and #name >= 3 and #name <= 24 and name:match("^[%w_%.%-%[%]]+$") ~= nil
end

local function validPassword(p) return type(p) == "string" and #p >= 6 and #p <= 72 end

function Accounts.connect(playerId) sessions[playerId] = { token = {}, tries = 0, lockUntil = 0 } end

function Accounts.of(playerId)
    local s = sessions[playerId]
    return s and s.account
end

function Accounts.disconnect(playerId)
    local s = sessions[playerId]
    sessions[playerId] = nil
    if s and s.account then
        online[s.account.id] = nil
        Accounts.save(s.account)
        Accounts.saveWorn(s.account)
        executeDatabase(
            db, "UPDATE accounts SET last_seen = ? WHERE id = ?", { os.time(), s.account.id }, report("save")
        )
    end
end

-- the callback still belongs to this connection, and the player is not logged in yet
local function current(playerId, token)
    local s = sessions[playerId]
    return s and s.token == token and not s.account and s or nil
end

local function busy(s)
    if s.pending then return "please wait" end
    if os.time() < s.lockUntil then return "too many tries, wait " .. (s.lockUntil - os.time()) .. " s" end
end

--- done(true, exists) or done(false, message)
function Accounts.lookup(playerId, name, done)
    local s = sessions[playerId]
    if not s or s.account then return end
    if not validName(name) then return done(false, "your name must be 3-24 letters, digits or _ . - [ ]") end
    local token = s.token
    queryDatabase(db, "SELECT id FROM accounts WHERE name = ?", { name }, function(success, rows, problem)
        if not current(playerId, token) then return end
        if not success then
            print("[Long Way Out] database lookup failed: " .. tostring(problem))
            return done(false, "accounts are unavailable, try again")
        end
        done(true, rows[1] ~= nil)
    end)
end

function Accounts.has(a, key)
    local item = Catalog.get(key)
    return item ~= nil and not item.broken and (item.price == 0 or a.owned[key] == true)
end

local function enter(playerId, s, row, done)
    if online[row.id] then return done(false, "that account is already playing") end
    local account = {
        id = row.id, name = row.name, coins = row.coins or 0, kills = row.kills or 0, owned = {}, guns = {}, worn = {},
        skin = row.skin or Catalog.DEFAULT,
    }
    online[row.id] = playerId
    s.account = account
    local token = s.token
    queryDatabase(db, "SELECT item FROM owned WHERE account = ?", { row.id }, function(success, rows, problem)
        if sessions[playerId] ~= s or s.token ~= token then return end
        if not success then
            print("[Long Way Out] database inventory failed: " .. tostring(problem))
        else
            for _, r in ipairs(rows) do
                account.owned[r.item] = true
            end
        end
        -- an item equipped but no longer owned (or no longer sold) falls back to the free one
        local item = Catalog.get(account.skin)
        if not item or item.type or item.kind or (item.price > 0 and not account.owned[account.skin]) then
            account.skin = Catalog.DEFAULT
        end
        executeDatabase(db, "UPDATE accounts SET last_seen = ? WHERE id = ?", { os.time(), row.id }, report("login"))
        queryDatabase(db, "SELECT type, item FROM equipped WHERE account = ?", { row.id }, function(got, list, why)
            if sessions[playerId] ~= s or s.token ~= token then return end
            if not got then
                print("[Long Way Out] database loadout failed: " .. tostring(why))
            else
                for _, r in ipairs(list) do
                    local gun = Catalog.get(r.item)
                    if gun and gun.type == r.type and account.owned[r.item] then
                        account.guns[r.type] = r.item
                    end
                end
            end
            queryDatabase(
                db,
                "SELECT item, bone, x, y, z, rx, ry, rz, size FROM worn WHERE account = ?",
                {
                    row.id,
                },
                function(read, things, trouble)
                    if sessions[playerId] ~= s or s.token ~= token then return end
                    if not read then
                        print("[Long Way Out] database wardrobe failed: " .. tostring(trouble))
                    else
                        for _, r in ipairs(things) do
                            if Accounts.has(account, r.item) then
                                account.worn[r.item] = Wardrobe.place(
                                    r.item, r.bone, r.x, r.y, r.z, r.rx, r.ry, r.rz, r.size
                                )
                            end
                        end
                    end
                    done(true, account)
                end
            )
        end)
    end)
end

function Accounts.login(playerId, name, password, done)
    local s = sessions[playerId]
    if not s or s.account then return end
    local why = busy(s)
    if why then return done(false, why) end
    if not validName(name) or not validPassword(password) then return done(false, "wrong name or password") end
    s.pending = true
    local token = s.token
    queryDatabase(
        db,
        "SELECT id, name, hash, coins, skin, kills FROM accounts WHERE name = ?",
        {
            name,
        },
        function(success, rows, problem)
            local s2 = current(playerId, token)
            if not s2 then return end
            s2.pending = nil
            if not success then
                print("[Long Way Out] database login failed: " .. tostring(problem))
                return done(false, "accounts are unavailable, try again")
            end
            local row = rows[1]
            if not row or not verifyPasswordBcrypt(password, row.hash) then
                s2.tries = s2.tries + 1
                if s2.tries >= TRIES then
                    s2.tries, s2.lockUntil = 0, os.time() + LOCK_S
                end
                return done(false, "wrong name or password")
            end
            enter(playerId, s2, row, done)
        end
    )
end

function Accounts.register(playerId, name, password, done)
    local s = sessions[playerId]
    if not s or s.account then return end
    local why = busy(s)
    if why then return done(false, why) end
    if not validName(name) then return done(false, "your name must be 3-24 letters, digits or _ . - [ ]") end
    if not validPassword(password) then return done(false, "passwords are 6-72 characters") end
    local hash = hashPasswordBcrypt(password, COST)
    if not hash or hash == "" then return done(false, "could not secure the password, try again") end
    s.pending = true
    local token, now = s.token, os.time()
    executeDatabase(
        db,
        "INSERT INTO accounts (name, hash, created_at, last_seen) VALUES (?, ?, ?, ?)",
        {
            name, hash, now, now,
        },
        function(success, result, problem)
            local s2 = current(playerId, token)
            if not s2 then return end
            s2.pending = nil
            if not success then
                if tostring(problem):find("UNIQUE") then return done(false, "that name is taken") end
                print("[Long Way Out] database register failed: " .. tostring(problem))
                return done(false, "accounts are unavailable, try again")
            end
            print("[Long Way Out] new account " .. name)
            enter(playerId, s2, { id = result.lastInsertRowId, name = name, coins = 0 }, done)
        end
    )
end

--- Buys an item. done(ok, message). One request per account at a time; the debit only happens when the balance
--- covers it and the item is not owned yet, and the ownership row only goes in when that debit happened.
function Accounts.buy(playerId, key, done)
    local s = sessions[playerId]
    local a = s and s.account
    local item = Catalog.get(key)
    if not a then return done(false, "log in to buy items") end
    if not item or item.broken or item.price <= 0 then return done(false, "that item is not for sale") end
    if a.owned[key] then return done(false, "you already own it") end
    if a.coins < item.price then return done(false, "not enough coins") end
    if s.pending then return done(false, "please wait") end
    Accounts.save(a)
    s.pending = true
    local token = s.token
    transactionDatabase(
        db,
        {
            {
                sql = [[UPDATE accounts SET coins = coins - ? WHERE id = ? AND coins >= ?
                  AND NOT EXISTS (SELECT 1 FROM owned WHERE account = ? AND item = ?)]],
                parameters = { item.price, a.id, item.price, a.id, key },
            },
            {
                sql = "INSERT INTO owned (account, item, price, bought_at) SELECT ?, ?, ?, ? WHERE changes() = 1",
                parameters = { a.id, key, item.price, os.time() },
            },
        },
        function(success, results, problem)
            if sessions[playerId] ~= s or s.token ~= token then return end
            s.pending = nil
            if not success then
                print("[Long Way Out] database purchase failed: " .. tostring(problem))
                return done(false, "the shop is unavailable, try again")
            end
            if results[1].changes ~= 1 or results[2].changes ~= 1 then return done(false, "purchase refused") end
            a.coins = a.coins - item.price
            a.owned[key] = true
            done(true, "bought " .. item.name)
        end
    )
end

function Accounts.equip(playerId, key)
    local a = Accounts.of(playerId)
    local item = Catalog.get(key)
    if not a or not item or item.kind or not Accounts.has(a, key) then return false end
    if item.type then
        -- one skin per gun type: the new one replaces the old; the standard look has no row
        a.guns[item.type] = not item.standard and key or nil
        if item.standard then
            executeDatabase(
                db, "DELETE FROM equipped WHERE account = ? AND type = ?", { a.id, item.type }, report("equip")
            )
        else
            executeDatabase(
                db, "INSERT OR REPLACE INTO equipped (account, type, item) VALUES (?, ?, ?)", { a.id, item.type, key },
                report("equip")
            )
        end
        return true
    end
    a.skin = key
    executeDatabase(db, "UPDATE accounts SET skin = ? WHERE id = ?", { key, a.id }, report("equip"))
    return true
end

local function keep(a, key, t)
    executeDatabase(
        db,
        "INSERT OR REPLACE INTO worn (account, item, bone, x, y, z, rx, ry, rz, size) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
        { a.id, key, t.bone, t.x, t.y, t.z, t.rx, t.ry, t.rz, t.size }, report("wardrobe")
    )
end

--- Puts something on at a place, or takes it off when there is none.
function Accounts.wear(playerId, key, place)
    local a = Accounts.of(playerId)
    if not a or (place and not Accounts.has(a, key)) then return false end
    a.worn[key] = place
    if place then
        keep(a, key, place)
    else
        executeDatabase(db, "DELETE FROM worn WHERE account = ? AND item = ?", { a.id, key }, report("wardrobe"))
    end
    return true
end

--- Places changed since the last save: dragging sends many, only the last one is written.
function Accounts.saveWorn(a)
    if a.wornChanged then
        a.wornChanged = nil
        for key, t in pairs(a.worn) do
            keep(a, key, t)
        end
    end
end

--- Adds or takes coins at once, never below nothing. Returns what really changed.
function Accounts.addCoins(playerId, n)
    local a = Accounts.of(playerId)
    n = math.max(-a.coins, n)
    a.coins, a.newCoins = a.coins + n, (a.newCoins or 0) + n
    Accounts.save(a)
    return n
end

--- Gives an item for free. False when they have it already.
function Accounts.grant(playerId, key)
    local a = Accounts.of(playerId)
    if not a or not Catalog.get(key) or Accounts.has(a, key) then return false end
    a.owned[key] = true
    executeDatabase(
        db, "INSERT OR IGNORE INTO owned (account, item, price, bought_at) VALUES (?, ?, 0, ?)",
        { a.id, key, os.time() }, report("gift")
    )
    return true
end

-- admins, bans and the admin log
local function rows(sql, args, done)
    queryDatabase(db, sql, args, function(success, list, problem)
        if not success then
            print("[Long Way Out] database admin read failed: " .. tostring(problem))
        end
        done(success and list or {})
    end)
end

function Accounts.isAdmin(account, done)
    rows("SELECT account FROM admins WHERE account = ?", { account }, function(list) done(list[1] ~= nil) end)
end
function Accounts.admins(done)
    rows(
        "SELECT admins.account, accounts.name, admins.by_name, admins.at FROM admins JOIN accounts ON accounts.id = admins.account ORDER BY accounts.name",
        {}, done
    )
end

--- by: who made them an admin; nil removes them.
function Accounts.setAdmin(account, by, done)
    local function finish(success, _, problem)
        report("admin")(success, nil, problem)
        done()
    end

    if by then
        executeDatabase(
            db, "INSERT OR REPLACE INTO admins (account, by_name, at) VALUES (?, ?, ?)", { account, by, os.time() },
            finish
        )
    else
        executeDatabase(db, "DELETE FROM admins WHERE account = ?", { account }, finish)
    end
end

function Accounts.findBan(name, ip, done)
    rows(
        [[SELECT reason, until_at FROM bans WHERE (until_at = 0 OR until_at > ?) AND (name = ? OR (ip <> '' AND ip = ?))
           ORDER BY until_at = 0 DESC, until_at DESC LIMIT 1]],
        { os.time(), name, ip },
        function(list) done(list[1]) end
    )
end

function Accounts.bans(done)
    rows(
        "SELECT id, name, reason, by_name, at, until_at FROM bans WHERE until_at = 0 OR until_at > ? ORDER BY id DESC LIMIT 100",
        { os.time() }, done
    )
end

function Accounts.ban(b, done)
    executeDatabase(
        db,
        "INSERT INTO bans (name, ip, reason, by_name, at, until_at) VALUES (?, ?, ?, ?, ?, ?)",
        {
            b.name, b.ip, b.reason, b.by, os.time(), b.until_at,
        },
        function(success, _, problem)
            report("ban")(success, nil, problem)
            done()
        end
    )
end

function Accounts.unban(id, done)
    executeDatabase(db, "DELETE FROM bans WHERE id = ?", { id }, function(success, _, problem)
        report("unban")(success, nil, problem)
        done()
    end)
end

function Accounts.log(who, what)
    executeDatabase(
        db, "INSERT INTO admin_log (at, who, what) VALUES (?, ?, ?)", { os.time(), who, what }, report("log")
    )
end
function Accounts.recent(done) rows("SELECT at, who, what FROM admin_log ORDER BY id DESC LIMIT 60", {}, done) end

--- Adds coins and kills earned since the last save. They are taken off the pending totals before the write and put
--- back if it fails, so nothing is paid twice or lost.
function Accounts.save(a)
    local coins, kills = a.newCoins or 0, a.newKills or 0
    if coins == 0 and kills == 0 then return end
    a.newCoins, a.newKills = 0, 0
    executeDatabase(
        db,
        "UPDATE accounts SET coins = coins + ?, kills = kills + ? WHERE id = ?",
        {
            coins, kills, a.id,
        },
        function(success, _, problem)
            if not success then
                a.newCoins, a.newKills = a.newCoins + coins, a.newKills + kills
                print("[Long Way Out] database save failed: " .. tostring(problem))
            end
        end
    )
end

function Accounts.earn(playerId, coins, kills)
    local a = Accounts.of(playerId)
    if a then
        a.coins, a.kills = a.coins + coins, a.kills + kills
        a.newCoins, a.newKills = (a.newCoins or 0) + coins, (a.newKills or 0) + kills
    end
end

return Accounts
