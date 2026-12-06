---@param recipe RecipePrototype
---@param factory FactoryData
local function checkMachine(recipe, factory)
    recipe:canUseMachine(factory.name)
    recipe:canUseMachine(factory) -- expect param-type-mismatch
    recipe:canUseMachine() -- expect missing-parameter
end
