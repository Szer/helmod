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

---@param child RecipeData|BlockData
---@param factory FactoryData
---@param prototype EntityPrototype
---@param parent BlockData
local function checkAssignment(child, factory, prototype, parent)
    local block, recipe = Model.splitBlock(child)
    if recipe then
        Model.setFactory(recipe, factory.name, factory.quality, factory.fuel, factory.fuel_quality)
        Model.setFactory(recipe, factory.name, factory.quality, factory.fuel, 1) -- expect param-type-mismatch
        ModelBuilder.setFactoryBlock(parent, recipe)
        ModelBuilder.setFactoryBlock(recipe, recipe) -- expect param-type-mismatch
    end
    if block then
        Model.setFactory(block, factory.name) -- expect param-type-mismatch
        ModelBuilder.setFactoryBlock(block, block) -- expect param-type-mismatch
    end
    prototype:getFluidboxPrototype("input")
    prototype:getFluidboxPrototype(1) -- expect param-type-mismatch
end
