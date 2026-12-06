local RowConstraints = require "math.RowConstraints"

---@param row RecipeData
---@param item ProductData
local function checkConstraint(row, item)
    RowConstraints.toggle(row, "iron-plate", {type="master", item=item, side="products"})
    RowConstraints.toggle(row, "iron-plate", {type="exclude", item=item})
    RowConstraints.toggle(row, "iron-plate", {type="master", item=item, side="product"}) -- expect assign-type-mismatch
    RowConstraints.toggle(row, "iron-plate", {type="main", item=item}) -- expect assign-type-mismatch
    RowConstraints.toggle(row, "iron-plate", {type="master"}) -- expect missing-fields
end
