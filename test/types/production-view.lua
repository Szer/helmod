local ConstraintView = require "gui.controls.ConstraintView"
local DisplayMode = require "gui.controls.DisplayMode"
local MatrixSupply = require "gui.controls.MatrixSupply"
local ProductionScroll = require "gui.ProductionScroll"

---@param list LuaGuiElement
local function checkView(list)
    ProductionScroll.sameBlock({}, {model_id="sheet", block_id="block"})
    ProductionScroll.sameBlock({}, {model_id="sheet"}) -- expect missing-fields
    ProductionScroll.addRowScroll(list, ConstraintView.side.products, "row")
    ProductionScroll.addRowScroll(list, "produtcs", "row") -- expect param-type-mismatch
    ConstraintView.hint(false, ConstraintView.action.product)
    ConstraintView.hint(false, ConstraintView.kind.master) -- expect param-type-mismatch
    ConstraintView.rowThreshold(false, DisplayMode.relative, 1, 10)
    ConstraintView.rowThreshold(false, "relativ", 1, 10) -- expect param-type-mismatch

    ---@type MatrixSupplyEdit
    local edit = {action=MatrixSupply.action, model_id="sheet", block_id="block", material="iron-plate"}
    edit = {action=MatrixSupply.action, model_id="sheet", block_id="block"} -- expect missing-fields
end
