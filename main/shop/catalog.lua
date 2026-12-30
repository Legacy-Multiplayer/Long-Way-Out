-- Survivor characters (one free, the rest bought with coins), weapon skins (one equipped per gun type; the standard
-- look is free) and the zombie models. Files: assets/skins, assets/weapons, assets/zombies
-- and icons in assets/web/icons.
local Wearables = require("shop.wearables")
local Catalog = { DEFAULT = "army" }

Catalog.skins = {
    { key = "army", name = "Desert Soldier", price = 0, model = 173001 },
    { key = "desert_heavy", name = "Desert Heavy", price = 150, model = 173002 },
    { key = "hat_white", name = "Scout I", price = 200, model = 173003 },
    { key = "hat_black", name = "Scout II", price = 200, model = 173004 },
    { key = "helmet_white", name = "Rifleman I", price = 300, model = 173005 },
    { key = "helmet_black", name = "Rifleman II", price = 300, model = 173006 },
    { key = "fighter", name = "Drifter", price = 350, model = 173007 },
    { key = "gas_mask_white", name = "Gas Mask I", price = 450, model = 173008 },
    { key = "gas_mask_black", name = "Gas Mask II", price = 450, model = 173009 },
    { key = "hazard", name = "Night Pilot", price = 600, model = 173010 },
    { key = "swat", name = "Special Forces", price = 800, model = 173011 },
    { key = "cavalry", name = "Air Cavalry", price = 1000, model = 173012 },
}

-- weapon: GTA's weapon ID; base: the weapon model a skin replaces
Catalog.types = {
    { key = "pistol", name = "Pistol", weapon = 22, base = 346 },
    { key = "silenced", name = "Silenced pistol", weapon = 23, base = 347 },
    { key = "deagle", name = "Desert Eagle", weapon = 24, base = 348 },
    { key = "shotgun", name = "Shotgun", weapon = 25, base = 349 },
    { key = "sawnoff", name = "Sawn-off", weapon = 26, base = 350 },
    { key = "combat", name = "Combat shotgun", weapon = 27, base = 351 },
    { key = "uzi", name = "Micro SMG", weapon = 28, base = 352 },
    { key = "tec9", name = "Tec-9", weapon = 32, base = 372 },
    { key = "smg", name = "SMG", weapon = 29, base = 353 },
    { key = "ak", name = "AK-47", weapon = 30, base = 355 },
    { key = "rifle", name = "M4", weapon = 31, base = 356 },
    { key = "country", name = "Country rifle", weapon = 33, base = 357 },
    { key = "sniper", name = "Sniper rifle", weapon = 34, base = 358 },
}
Catalog.weapons = {
    { key = "m4_temukau", type = "rifle", name = "M4A4 Temukau", price = 1200, model = 174001 },
    { key = "ak_printstream", type = "ak", name = "AK-47 Printstream", price = 1200, model = 174002 },
    { key = "fulmi_silenced", type = "silenced", name = "Fulmicotone Silenced", price = 250, model = 174003 },
    { key = "fulmi_deagle", type = "deagle", name = "Fulmicotone Eagle", price = 500, model = 174004 },
    { key = "fulmi_shotgun", type = "shotgun", name = "Fulmicotone Pump", price = 400, model = 174005 },
    { key = "fulmi_sawnoff", type = "sawnoff", name = "Fulmicotone Sawn-off", price = 300, model = 174006 },
    { key = "fulmi_combat", type = "combat", name = "Fulmicotone Combat", price = 600, model = 174007 },
    { key = "fulmi_uzi", type = "uzi", name = "Fulmicotone Micro", price = 300, model = 174008 },
    { key = "fulmi_tec9", type = "tec9", name = "Fulmicotone Tec-9", price = 300, model = 174009 },
    { key = "fulmi_smg", type = "smg", name = "Fulmicotone SMG", price = 450, model = 174010 },
    { key = "fulmi_ak", type = "ak", name = "Fulmicotone AK", price = 700, model = 174011 },
    { key = "fulmi_rifle", type = "rifle", name = "Fulmicotone M4", price = 700, model = 174012 },
    { key = "fulmi_country", type = "country", name = "Fulmicotone Hunter", price = 300, model = 174013 },
    { key = "fulmi_sniper", type = "sniper", name = "Fulmicotone Sniper", price = 800, model = 174014 },
}

Catalog.zombies = {}
for i, file in ipairs({
    "baggage", "soldier", "patient", "pilot", "police_a", "rural", "shirt", "plaid", "suit_a", "surgeon", "tshirt",
    "worker", "sandals", "jeans", "police_b", "doctor", "suit_b", "office_woman", "torn", "clerk", "pumpkin",
}) do
    Catalog.zombies[i] = { file = file, model = 173100 + i }
end
Catalog.RARE = 173121 -- the pumpkin head: a rare find, worth extra coins

local byKey = {}
for _, item in ipairs(Catalog.skins) do
    byKey[item.key] = item
end
for _, item in ipairs(Catalog.weapons) do
    byKey[item.key] = item
end
for _, item in ipairs(Wearables.items) do
    byKey[item.key] = item
end
local types = {}
for _, t in ipairs(Catalog.types) do
    types[t.key] = t
    byKey["std_" .. t.key] = { key = "std_" .. t.key, name = t.name, type = t.key, price = 0, standard = true }
end
function Catalog.get(key) return byKey[key] end

--- Everything with a price.
function Catalog.forSale()
    local list = {}
    for _, items in ipairs({ Catalog.skins, Catalog.weapons, Wearables.items }) do
        for _, i in ipairs(items) do
            if i.price > 0 and not i.broken then
                list[#list + 1] = i
            end
        end
    end
    return list
end

function Catalog.model(key)
    local item = byKey[key] or byKey[Catalog.DEFAULT]
    return item.broken and 287 or item.model
end

--- What to give for a gun type with this skin equipped, and the picture that goes with it.
function Catalog.weapon(kind, key)
    local item = key and byKey[key]
    if item and item.type == kind and item.model and not item.broken then return item.model, "w_" .. key end
    return types[kind].weapon, "w_" .. kind
end

--- What a key puts on a bone: an object model or an effect, with its starting place. Guns work in any look.
function Catalog.wearable(key)
    local item = byKey[key]
    if not item or item.broken then return nil end
    if item.kind then return item end
    if not item.type then return nil end
    if not item.worn then
        item.worn = setmetatable({ model = item.standard and types[item.type].base or item.model + 1000 }, {
            __index = Wearables.guns[item.type],
        })
    end
    return item.worn
end

--- Whether a reported weapon ID is this gun type, in its standard look or any skin.
function Catalog.isWeapon(kind, id)
    if types[kind].weapon == id then return true end
    for _, item in ipairs(Catalog.weapons) do
        if item.type == kind and item.model == id then return true end
    end
    return false
end

--- Name, picture and gun type of a weapon ID in someone's hands: a bought look or GTA's own.
local inHand

function Catalog.held(id)
    if not inHand then
        inHand = {}
        for _, t in ipairs(Catalog.types) do
            inHand[t.weapon] = { name = t.name, picture = "w_" .. t.key, type = t.key }
        end
        for _, item in ipairs(Catalog.weapons) do
            inHand[item.model] = { name = item.name, picture = "w_" .. item.key, type = item.type }
        end
    end
    return inHand[id]
end

function Catalog.register()
    local function add(item, folder, base)
        local path = folder .. "/" .. (item.file or item.key)
        local ok, problem = registerCustomModel(item.model, MODEL.PED, {
            baseModel = base, dff = path .. ".dff", txd = path .. ".txd",
        })
        if not ok then
            item.broken = true
            print("[Long Way Out] " .. path .. " not registered: " .. tostring(problem))
        end
        return ok and 1 or 0
    end

    local n = 0
    for _, item in ipairs(Catalog.skins) do
        n = n + add(item, "skins", 287)
    end
    for _, item in ipairs(Catalog.weapons) do
        local path = "weapons/" .. item.key
        local ok, problem = registerCustomModel(item.model, MODEL.WEAPON, {
            baseModel = types[item.type].base, dff = path .. ".dff", txd = path .. ".txd",
        })
        -- the same gun once more as an object, to wear on the body
        if ok then
            ok, problem = registerCustomModel(item.model + 1000, MODEL.OBJECT, {
                baseModel = 1337, dff = path .. ".dff", txd = path .. ".txd", col = "weapons/worn.col",
            })
        end
        if ok then
            n = n + 1
        else
            item.broken = true
            print("[Long Way Out] " .. path .. " not registered: " .. tostring(problem))
        end
    end
    local good = {}
    for _, item in ipairs(Catalog.zombies) do
        n = n + add(item, "zombies", 101)
        if not item.broken then
            good[#good + 1] = item
        end
    end
    Catalog.zombies = good
    return n
end

--- Everything the shop and inventory pages show.
function Catalog.json(owned, skin, guns)
    local function list(items, equipped)
        local parts = {}
        for _, item in ipairs(items) do
            if not item.broken then
                parts[#parts + 1] = string.format(
                    '{"key":"%s","name":"%s","type":"%s","price":%d,"owned":%s,"equipped":%s}', item.key, item.name,
                    item.type or item.kind or "", item.price, tostring(item.price == 0 or owned[item.key] == true),
                    tostring(equipped(item))
                )
            end
        end
        return "[" .. table.concat(parts, ",") .. "]"
    end

    local kinds, all = {}, {}
    for i, t in ipairs(Catalog.types) do
        kinds[i] = string.format('{"key":"%s","name":"%s"}', t.key, t.name)
        all[#all + 1] = byKey["std_" .. t.key]
    end
    for _, item in ipairs(Catalog.weapons) do
        all[#all + 1] = item
    end
    return string.format(
        '{"wear":%s,"chars":%s,"guns":%s,"types":[%s]}', list(Wearables.items, function() return false end),
        list(Catalog.skins, function(i) return i.key == skin end),
        list(all, function(i) return (guns[i.type] or "std_" .. i.type) == i.key end), table.concat(kinds, ",")
    )
end

return Catalog
