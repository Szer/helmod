local Player = require "model.Player"

---@param recipe RecipeData
local function checkPipette(recipe)
    Player.setSmartToolRecipeConstantCombinator(recipe, "ingredient", -1, true)
    Player.setSmartToolRecipeDisplayPanel(recipe, "product", 1, false)
    Player.setSmartToolRecipeConstantCombinator(recipe, "ingredients", -1) -- expect param-type-mismatch
    Player.setSmartToolRecipeDisplayPanel(recipe, "product", true, false) -- expect param-type-mismatch
end
