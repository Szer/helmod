local Pivot = require "math.balance.Pivot"
local Profile = require "math.linked.Profile"

---@param block BlockData
---@param recipe RecipeData
---@param row MatrixRowParameters
local function checkRows(block, recipe, row)
    Profile.append(block, block, 1)
    Profile.append(recipe, block, 1) -- expect param-type-mismatch
    Profile.append(block, recipe, 1) -- expect param-type-mismatch
    row.temperature_transfer = {output=1, yields={1}}
    row.temperature_transfer = {yields={1}} -- expect missing-fields
end

---@param solver BalancePivotSolver<Matrix>
---@param matrix Matrix
---@param choice SelectedPivot
local function checkPivot(solver, matrix, choice)
    Pivot.apply(solver, matrix, choice.row, choice.column)
    Pivot.apply(solver, matrix,
        choice.column, -- expect param-type-mismatch
        choice.row) -- expect param-type-mismatch
end
