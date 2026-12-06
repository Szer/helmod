local ConstraintKind = require "math.balance.ConstraintKind"
local RowConstraints = {}

---An empty map means the player cleared the selection, even if a legacy field remains.
---@param child RecipeData|BlockData
---@return table<string, ContraintData>?
function RowConstraints.read(child)
    if child.contraints ~= nil then return child.contraints end
    local legacy = child.contraint
    if legacy and legacy.name then return {[legacy.name]=legacy} end
    return nil
end

---@class ConstraintSelection : ContraintData
---@field item ProductData

---@param child RecipeData|BlockData
---@param key string Material key including quality or temperature
---@param selection ConstraintSelection
function RowConstraints.toggle(child, key, selection)
    local constraints = RowConstraints.read(child) or {}
    local previous = constraints[key]
    if previous and previous.type == selection.type and (not previous.side or not selection.side or previous.side == selection.side) then
        constraints[key] = nil
    else
        constraints[key] = selection
    end
    child.contraints = constraints
end

---A main material takes precedence over the largest unmet demand. Excluded materials never drive a row.
---@param matrix Matrix
---@param xrow integer
---@param invert boolean
---@param consumer boolean
---@param exports? table<string,boolean> Materials supplied by separate linked profiles
---@param linkedKey? string Material supplied by this profile
---@return integer column Zero when no material matches
function RowConstraints.selectColumn(matrix, xrow, invert, consumer, exports, linkedKey)
    local row = matrix.rows[xrow]
    local balance = matrix.rows[#matrix.rows]
    local params = matrix.parameters[xrow]
    local reverse = consumer or params.voider == 1
    local best, maximum = 0, 0
    local hasMain = false
    for index, column in ipairs(matrix.columns) do
        local key = column.key
        if exports and exports[key] and linkedKey ~= key then goto continue end
        if params.vent_material and params.vent_material ~= key then goto continue end
        local amount = row[index] or 0
        if reverse then amount = -amount end
        if (invert and amount < 0) or (not invert and amount > 0) then
            local constraint = params.contraints and params.contraints[key]
            local demand = balance[index]
            if reverse then demand = -demand end
            local crafts = -demand / amount
            if constraint and constraint.type == ConstraintKind.master then
                best, hasMain = index, true
            elseif not constraint and not hasMain and crafts > maximum then
                best, maximum = index, crafts
            end
        end
        ::continue::
    end
    return best
end

return RowConstraints
