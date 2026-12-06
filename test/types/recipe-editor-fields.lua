local SiloPartControl = require "gui.controls.SiloPartControl"

---@param field RecipeEditorField
local function checkRecipeField(field)
    field("editor", "recipe-update-production", "sheet", "block", "recipe")
    field("editor", "recipe-update-production", "sheet", "block") -- expect missing-parameter
    field("editor", "recipe-update-spoilage", "sheet", "block", "recipe")
    field("editor", "recipe-update-spoilage", "sheet", "block") -- expect missing-parameter
    field("editor", "boiler-inlet-update", "sheet", "block") -- expect missing-parameter
    field("editor", "fusion-neighbours-update", "sheet", "block") -- expect missing-parameter
    field("editor", "fusion-inlet-update", "sheet", "block") -- expect missing-parameter
    field("editor", "fusion-neighbour-update", "sheet", "block", "recipe") -- expect param-type-mismatch
end

---@param model ModelData
---@param block BlockData
---@param recipe RecipeData
local function checkRecipeEdit(model, block, recipe)
    SiloPartControl.buttonArgs{action=SiloPartControl.action, model_id=model.id, block_id=block.id, recipe_id=recipe.id, silo=recipe.factory.name}
    SiloPartControl.buttonArgs{action=SiloPartControl.action, model_id=model.id, block_id=block.id, recipe_id=recipe.id} -- expect missing-fields
    ModelCompute.update(model, block)
    ModelCompute.update(model, recipe) -- expect param-type-mismatch
end
