local Toolbar = require "gui.controls.BlockToolbar"
local Header = require "gui.controls.BlockHeader"
local Mode = require "gui.controls.BlockMode"
local ProductionBlockMode = require "model.ProductionBlockMode"

---@param block ProductionBlockButton
---@param model ProductionModelButton
---@param panel ProductionPanelButton
---@param cell ProductionBlockCell
---@param combinator ProductionCombinatorButton
local function checkButtons(block, model, panel, cell, combinator)
    block("panel", Toolbar.action.reset, "sheet", "block")
    block("panel", Header.action.clear, "sheet", "block")
    block("panel", Mode.action.input, "sheet", "block")
    cell("panel", Mode.action.icon, "sheet", "child")
    panel("panel", Toolbar.action.logistics)
    model("panel", "refresh-model", "sheet")
    combinator("panel", "block-combinator-select", "sheet", "block", "products")

    block("panel", "display-count-dep", "sheet", "block") -- expect param-type-mismatch
    block("panel", Toolbar.action.reset, "sheet") -- expect missing-parameter
    block("panel", "block-reset-inpt", "sheet", "block") -- expect param-type-mismatch
    block("panel", Header.action.clear, "sheet") -- expect missing-parameter
    block("panel", Mode.action.consumer, "sheet", 1) -- expect param-type-mismatch
    block("panel", Mode.action.icon, "sheet", "block") -- expect param-type-mismatch
    cell("panel", "row-bock-mode", "sheet", "child") -- expect param-type-mismatch
    cell("panel", Mode.action.icon, "sheet") -- expect missing-parameter
    panel("panel", Toolbar.action.deep) -- expect param-type-mismatch
    panel("panel", Toolbar.action.logistics, "sheet") -- expect redundant-parameter
    model("panel", "refresh-model") -- expect missing-parameter
    combinator("panel", "block-combinator-select", "sheet", "block", "product") -- expect param-type-mismatch
end

---@param block ProductionBlockDropDown
---@param model ProductionModelDropDown
---@param panel ProductionPanelDropDown
---@param target BlockData
local function checkSelectors(block, model, panel, target)
    panel("panel", Toolbar.action.location)
    model("panel", "change-time", "sheet")
    block("panel", "change-computing", "sheet", "block")
    panel("panel", Toolbar.action.location, "sheet") -- expect redundant-parameter
    panel("panel", Toolbar.action.logistics) -- expect param-type-mismatch
    model("panel", "change-time") -- expect missing-parameter
    block("panel", "change-computing", "sheet") -- expect missing-parameter
    ProductionBlockMode.toggle(target, "by_factory") -- expect param-type-mismatch
end
