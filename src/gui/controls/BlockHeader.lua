local BlockHeader = {}

---@enum BlockHeaderAction
BlockHeader.action = {
    ingredients = "block-all-ingredient-visible",
    products = "block-all-product-visible",
    clear = "block-reset-input",
}

BlockHeader.setting = {ingredients = "block_all_ingredient_visible", products = "block_all_product_visible"}
BlockHeader.tooltip = {filter = "helmod_button.all-product-visible", ingredients = "helmod_button.all-ingredient-visible", clear = "helmod_button.clear"}

return BlockHeader
