local BlockMode = {}

---@enum BlockModeAction
BlockMode.action = {
    icon = "row-block-mode",
    consumer = "block-consumer",
    input = "block-by-product",
}

BlockMode.label = {
    consumer = "helmod_label.block-consumer",
    producer = "helmod_label.block-no-consumer",
    product = "helmod_label.input-product",
    ingredient = "helmod_label.input-ingredient",
    edit = "tooltip.edit-sub-block",
}

---@class BlockModeTarget
---@field model_id string
---@field block_id string

---@class BlockIconClick : BlockModeTarget
---@field action "row-block-mode"

---@class ToggleConsumer : BlockModeTarget
---@field action "block-consumer"

---@class ToggleInput : BlockModeTarget
---@field action "block-by-product"

---@alias BlockModeClick BlockIconClick|ToggleConsumer|ToggleInput

---@param click BlockModeClick
---@return BlockModeAction action, string model_id, string block_id
function BlockMode.buttonArgs(click)
    return click.action, click.model_id, click.block_id
end

return BlockMode
