local Toolbar = require "gui.controls.BlockToolbar"
local Header = require "gui.controls.BlockHeader"
local Mode = require "gui.controls.BlockMode"
local ProductionBlockMode = require "model.ProductionBlockMode"

---@param block BlockData
local function checkToolbar(block)
    Toolbar.panelAction{action=Toolbar.action.location}
    Toolbar.buttonArgs{action=Toolbar.action.reset, model_id="sheet", block_id="block"}
    Toolbar.panelAction{action=Toolbar.action.deep} -- expect assign-type-mismatch
    Toolbar.buttonArgs{action="display-count-dep", model_id="sheet", block_id="block"} -- expect assign-type-mismatch
    Toolbar.buttonArgs{action=Toolbar.action.reset, model_id="sheet"} -- expect missing-fields

    Header.buttonArgs{action="block-reset-inpt", model_id="sheet", block_id="block"} -- expect assign-type-mismatch
    Header.buttonArgs{action=Header.action.clear, model_id="sheet"} -- expect missing-fields
    Mode.buttonArgs{action="row-bock-mode", model_id="sheet", block_id="block"} -- expect assign-type-mismatch
    Mode.buttonArgs{action=Mode.action.icon, model_id="sheet"} -- expect missing-fields
    ProductionBlockMode.toggle(block, "by_factory") -- expect param-type-mismatch
end
