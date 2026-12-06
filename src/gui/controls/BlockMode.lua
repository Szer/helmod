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

return BlockMode
