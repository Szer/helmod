local FluidFlow = require "data.FluidFlow"

---@param block BlockData
---@param recipe RecipeData
---@param fluid ProductData
local function checkFlow(block, recipe, fluid)
    FluidFlow.produced(block, fluid)
    FluidFlow.consumed(recipe, fluid)
    FluidFlow.produced(fluid, fluid) -- expect param-type-mismatch
    FluidFlow.consumed(recipe, recipe) -- expect param-type-mismatch
    FluidFlow.each(recipe, {product=FluidFlow.produced}) -- expect param-type-mismatch
    FluidFlow.each(block, {activeOnly=true}) -- expect missing-fields
end
