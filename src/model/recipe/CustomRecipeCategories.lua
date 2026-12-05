local CustomRecipeCategories = {}

---@class CustomRecipeCategoryFields
---@field categories? string[]
---@field category? string

---@param recipe CustomRecipeCategoryFields
---@param default string
---@return string[]
function CustomRecipeCategories.read(recipe, default)
    if recipe.categories ~= nil and #recipe.categories > 0 then
        return recipe.categories
    end
    return {recipe.category or default}
end

return CustomRecipeCategories
