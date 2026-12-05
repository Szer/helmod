local Generator = {}

---@param maxFlow number Fluid units per second
---@param maxPower number Watts
---@param joules number Electrical energy per unit of fuel, after efficiency
---@param scale boolean
---@param destroyUnusable boolean
---@return number flow Units per second
---@return number power Watts
function Generator.fullLoad(maxFlow, maxPower, joules, scale, destroyUnusable)
    if joules <= 0 then return destroyUnusable and maxFlow or 0, 0 end
    local power = math.min(maxPower, maxFlow * joules)
    if scale then return power / joules, power end
    return maxFlow, power
end

---@class GeneratorFluidProduct
---@field name string
---@field type "fluid"
---@field amount number Fluid units
---@field temperature number Degrees Celsius

return Generator
