local BlockToolbar = {}

---@enum BlockToolbarAction
BlockToolbar.action = {
    electricity = "model-with-energy",
    deep = "display-count-deep",
    limit = "block-limit",
    reset = "reset-production",
    logistics = "change-logistic",
    item = "change-logistic-item",
    fluid = "change-logistic-fluid",
    location = "change-location",
}

BlockToolbar.tooltip = {
    enableElectricity = "helmod_label.with-electrical-consumption",
    disableElectricity = "helmod_label.without-electrical-consumption",
    deep = "tooltip.display-deep-count",
    limit = "helmod_label.assembler-limitation",
    reset = "helmod_button.reset-block-production",
    logistics = "tooltip.display-logistic-row",
}

BlockToolbar.setting = {
    deep = "display_count_deep",
    logistics = "display_logistic_row",
    item = "logistic_row_item",
    fluid = "logistic_row_fluid",
}

---@class BlockToolbarTarget
---@field model_id string
---@field block_id string

---@class ToolbarElectricity : BlockToolbarTarget
---@field action "model-with-energy"

---@class ToolbarDeep : BlockToolbarTarget
---@field action "display-count-deep"

---@class ToolbarLimit : BlockToolbarTarget
---@field action "block-limit"

---@class ToolbarReset : BlockToolbarTarget
---@field action "reset-production"

---@class ToolbarLogistics
---@field action "change-logistic"

---@class ToolbarItem
---@field action "change-logistic-item"

---@class ToolbarFluid
---@field action "change-logistic-fluid"

---@class ToolbarLocation
---@field action "change-location"

---@alias ScopedToolbarEdit ToolbarDeep|ToolbarLimit|ToolbarReset|ToolbarElectricity
---@alias PanelToolbarEdit ToolbarLogistics|ToolbarItem|ToolbarFluid|ToolbarLocation

---@param edit PanelToolbarEdit
---@return BlockToolbarAction
function BlockToolbar.panelAction(edit)
    return edit.action
end

---@param edit ScopedToolbarEdit
---@return BlockToolbarAction action, string model_id, string block_id
function BlockToolbar.buttonArgs(edit)
    return edit.action, edit.model_id, edit.block_id
end

---@param event {action?:string}
---@return PanelToolbarEdit?
function BlockToolbar.decodePanel(event)
    local action = event.action
    if action == BlockToolbar.action.logistics or action == BlockToolbar.action.item
        or action == BlockToolbar.action.fluid or action == BlockToolbar.action.location then
        return {action=action}
    end
end

---@param event {action?:string,item1?:string,item2?:string}
---@return ScopedToolbarEdit?
function BlockToolbar.decodeBlock(event)
    local action = event.action
    if event.item1 and event.item2 and (action == BlockToolbar.action.deep
        or action == BlockToolbar.action.limit or action == BlockToolbar.action.reset or action == BlockToolbar.action.electricity) then
        return {action=action, model_id=event.item1, block_id=event.item2}
    end
end

---@generic Handler
---@param named table<string, Handler>
---@return table<BlockToolbarAction, Handler>
function BlockToolbar.bind(named)
    local byAction = {}
    for name, handler in pairs(named) do
        byAction[BlockToolbar.action[name]] = handler
    end
    return byAction
end

return BlockToolbar
