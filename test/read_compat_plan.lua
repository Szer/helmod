local function checkSheet(sheet)
    ModelCompute.updateNow(sheet)
    local block = sheet.block_root
    local _, row = next(block.children)
    assert(row and row.factory.name == "chemical-plant", "retain the selected machine")
    local prototype = RecipePrototype(row)
    assert(prototype:getCategory() == "chemistry", "retain the custom recipe category")
    local machines = {}
    for _, machine in pairs(prototype:getAllowedMachines()) do machines[machine.name] = true end
    assert(machines["chemical-plant"] and not machines["assembling-machine-1"], "select machines for chemistry")
    assert(block.products["copper-plate"].amount == 4 and block.ingredients["iron-plate"].amount == 6)
    assert(row.factory.count == 2, "two chemical plants for four plates per second")
end

script.on_nth_tick(1, function()
    Player.set{name="Test", index=1, force=game.forces.player, mod_settings=settings.global, admin=true}
    checkSheet(storage.models[storage.compat_sheet])
    local exported = assert(Converter.read(storage.compat_export))
    local imported = Model.newModel()
    imported.time = exported.time
    ModelBuilder.copyModel(imported, exported)
    checkSheet(imported)
    local name = next(storage.customized_recipes)
    local custom = Player.getCustomizedRecipe(name)
    Player.setCustomizedRecipe(custom)
    assert(storage.customized_recipes[name].categories[1] == "chemistry", "save in upstream format")
    checkSheet(imported)
    custom.categories = {"chemistry", "smelting"}
    Player.setCustomizedRecipe(custom)
    local categories = RecipePrototype(Player.getCustomizedRecipe(name)):getAllCategories()
    assert(categories[1] == "chemistry" and categories[2] == "smelting", "preserve all upstream categories")

    storage.customized_recipes = {}
    local standard = assert(Converter.read(storage.compat_standard))
    local fresh = Model.newModel()
    fresh.time = standard.time
    ModelBuilder.copyModel(fresh, standard)
    ModelCompute.updateNow(fresh)
    local root = fresh.block_root
    local _, gear = next(root.children)
    assert(gear.factory.name == "assembling-machine-1" and gear.factory.count == 2, "standalone sheet machines")
    assert(root.products["iron-gear-wheel"].amount == 2 and root.ingredients["iron-plate"].amount == 4)
    log("PLAN COMPATIBILITY PASSED")
    script.on_nth_tick(1, nil)
end)
