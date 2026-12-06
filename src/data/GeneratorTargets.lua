local EntityType = require "model.EntityType"
local ConstraintSide = require "math.balance.ConstraintSide"
local GeneratorTargets = {}

-- Upstream generator plans used the outlet fluid's maximum temperature as the product key.
---@param factory FactoryData
---@return string? oldKey
---@return GeneratorFluidProduct?
local function replacement(factory)
    local machine = EntityPrototype(factory)
    if machine:getType() ~= EntityType.generator then return end
    local outlet = machine:getFluidProductionFilter()
    local returned = machine:getGeneratorFluidProduct()
    if not outlet or not returned or outlet.name ~= returned.name or outlet.max_temperature == returned.temperature then return end
    local old = Product{name=outlet.name, type="fluid", temperature=outlet.max_temperature}:getTableKey()
    return old, returned
end

---@param constraints table<string, ContraintData>?
---@param old string
---@param output GeneratorFluidProduct
local function moveConstraint(constraints, old, output)
    local constraint = constraints and constraints[old]
    if not constraint or constraint.side == ConstraintSide.ingredients then return end
    local key = Product(output):getTableKey()
    if constraints[key] then return end
    if constraint.item then
        local item = table.deepcopy(constraint.item)
        item.temperature, item.key = output.temperature, key
        constraint.item = item
    end
    constraints[old], constraints[key] = nil, constraint
end

---@param block BlockData
---@param products table<string, ProductData> Current outputs keyed by material and temperature
---@param ingredients table<string, ProductData> Current inputs keyed by material and temperature
function GeneratorTargets.restore(block, products, ingredients)
    ---@type table<string,GeneratorFluidProduct|false>
    local replacements = {}
    ---@param children table<string, RecipeData|BlockData>
    local function collect(children)
        for _, row in pairs(children) do
            if Model.isBlock(row) then
                collect(row.children)
            elseif row.type == defines.mod.recipes.energy.name then
                local old, output = replacement(row.factory)
                if old and output then
                    if children == block.children then moveConstraint(row.contraints, old, output) end
                    local previous = replacements[old]
                    if previous == nil then
                        replacements[old] = output
                    elseif previous and previous.temperature ~= output.temperature then
                        replacements[old] = false
                    end
                end
            end
        end
    end
    collect(block.children)
    for old, output in pairs(replacements) do
        if output and not products[old] then
            local key = Product(output):getTableKey()
            local previous = block.products and block.products[old]
            if products[key] and previous and previous.input ~= nil then
                local current = block.products[key]
                if not current or current.input == nil then products[key].input = previous.input end
            end
            if not ingredients[old] then moveConstraint(block.contraints, old, output) end
        end
    end
end

return GeneratorTargets
