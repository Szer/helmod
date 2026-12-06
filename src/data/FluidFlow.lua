local FluidFlow = {}

---@alias FluidVisitor fun(child:RecipeData|BlockData, fluid:ProductData)

---@class FluidTraversal
---@field product FluidVisitor
---@field ingredient? FluidVisitor
---@field activeOnly? boolean Use solved counts to skip idle rows

---Nested blocks expose their net flows. Only recipe rows need their materials expanded.
---@param block BlockData
---@param visit FluidTraversal
function FluidFlow.each(block, visit)
    for _, child in pairs(block.children) do
        if not visit.activeOnly or (child.count and child.count > 0) then
            local products, ingredients
            if Model.isBlock(child) then
                products, ingredients = child.products, child.ingredients
            else
                local recipe = RecipePrototype(child)
                products = recipe:getQualityProducts(child)
                if visit.ingredient then ingredients = recipe:getQualityIngredients(child) end
            end
            for _, product in pairs(products) do
                if product.type == "fluid" then visit.product(child, product) end
            end
            if visit.ingredient then
                for _, ingredient in pairs(ingredients) do
                    if ingredient.type == "fluid" then visit.ingredient(child, ingredient) end
                end
            end
        end
    end
end

---@param child RecipeData|BlockData
---@param product ProductData
---@return number units Quantity produced over the planning period
function FluidFlow.produced(child, product)
    if Model.isBlock(child) then return product.amount * child.count end
    return Product(product):countProduct(child)
end

---@param child RecipeData|BlockData
---@param ingredient ProductData
---@return number units Quantity consumed over the planning period
function FluidFlow.consumed(child, ingredient)
    if Model.isBlock(child) then return ingredient.amount * child.count end
    return Product(ingredient):countIngredient(child)
end

return FluidFlow
