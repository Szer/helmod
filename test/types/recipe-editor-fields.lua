---@param field RecipeEditorField
local function checkRecipeField(field)
    field("editor", "recipe-update-production", "sheet", "block", "recipe")
    field("editor", "recipe-update-production", "sheet", "block") -- expect missing-parameter
    field("editor", "boiler-inlet-update", "sheet", "block") -- expect missing-parameter
    field("editor", "fusion-neighbours-update", "sheet", "block") -- expect missing-parameter
    field("editor", "fusion-inlet-update", "sheet", "block") -- expect missing-parameter
    field("editor", "fusion-neighbour-update", "sheet", "block", "recipe") -- expect param-type-mismatch
end
