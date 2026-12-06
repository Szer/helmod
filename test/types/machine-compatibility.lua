local FixedRecipe = require "model.recipe.FixedRecipe"
local RecipeTypes = require "model.recipe.RecipeTypes"

---@param recipe RecipePrototype
---@param factory FactoryData
local function checkMachine(recipe, factory)
    recipe:canUseMachine(factory.name)
    recipe:canUseMachine(factory) -- expect param-type-mismatch
    recipe:canUseMachine() -- expect missing-parameter
    FixedRecipe.allows({fixed_recipe={name="copper-cable"}}, RecipeTypes.recipe.name, "iron-gear-wheel")
    FixedRecipe.allows({fixed_recipe="copper-cable"}, RecipeTypes.recipe.name, "iron-gear-wheel") -- expect assign-type-mismatch
end
