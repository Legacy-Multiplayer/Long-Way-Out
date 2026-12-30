-- The maps and what there is to do on them. A map is a list of objectives played from top to bottom:
--   key, phase (safe, level, holdout, escape), goal { title, line or function }, target (what the arrow points at),
--   marks (floating arrows), and one way on to `next`: reach { x0, y0, x1, y1 }, hold (times the difficulty's seconds)
--   or an offer. open, radio and begin happen when it starts, done when a hold-out is over; checkpoint = true saves the
--   way so far.
-- Positions are local map coordinates, x east and y north.
local IPL = require("IPL")
local Maps = { order = { "coldwater", "harrow" } }
Maps.coldwater = require("maps.coldwater")
Maps.harrow = require("maps.harrow")

for _, key in ipairs(Maps.order) do
    local map = Maps[key]
    map.key, map.steps, map.count = key, {}, #map.list
    for i, step in ipairs(map.list) do
        step.number, map.steps[step.key] = i, step
    end
end

--- Registers the pieces of every map (resources/maps/<map>.ide). Fills `models` with name -> model ID and returns how
--- many there are.
function Maps.register(models)
    local count = 0
    for _, key in ipairs(Maps.order) do
        local map = Maps[key]
        local catalogue, problem = IPL.registerIDE("resources/maps/" .. map.folder .. ".ide", {
            assetPath = "maps/" .. map.folder, firstModelId = map.firstModel, baseModel = 1337,
        })
        assert(catalogue, problem)
        map.catalogue, map.pieces = catalogue, {}
        for i, definition in ipairs(catalogue.definitions) do
            local model = catalogue.models[definition.name]
            models[definition.name], map.pieces[i] = model, model
        end
        count = count + #map.pieces
    end
    return count
end

--- Puts the fixed pieces of a map into a dimension. Remove them with :destroy().
function Maps.place(map, dimension)
    local placed, problem = IPL.load("resources/maps/" .. map.folder .. ".ipl", {
        ide = map.catalogue, dimension = dimension, offset = map.data.origin,
    })
    assert(placed, problem)
    assert(
        placed:spawn(function(_, success, why)
            if not success then
                print("[Long Way Out] " .. map.name .. " could not be placed: " .. tostring(why))
            end
        end)
    )
    return placed
end

return Maps
