-- Runs inside the source mod so the save and exported sheet use its real formats.
script.on_init(function()
    Player.set{name="Test", index=1, force=game.forces.player, mod_settings=settings.global, admin=true}
    local custom = Model.newCustomizedRecipe()
    if script.mod_name == "helmod" then
        custom.categories = {"chemistry"}
    else
        custom.category = "chemistry"
    end
    custom.ingredients = {{name="iron-plate", type="item", amount=3, quality="normal"}}
    custom.products = {{name="copper-plate", type="item", amount=2, quality="normal"}}
    Player.setCustomizedRecipe(custom)
    local sheet = Model.newModel()
    local block, row = ModelBuilder.addRecipeIntoProductionBlock(sheet, sheet.block_root, custom.name, custom.type)
    Model.setFactory(row, "chemical-plant")
    ModelCompute.update(sheet)
    block.products["copper-plate"].input = 4
    ModelCompute.update(sheet)
    assert(block.ingredients["iron-plate"].amount == 6 and row.factory.name == "chemical-plant")
    storage.compat_export = Converter.write(sheet)
    storage.compat_sheet = sheet.id
    local standard = Model.newModel()
    local root, gear = ModelBuilder.addRecipeIntoProductionBlock(standard, standard.block_root, "iron-gear-wheel", "recipe")
    Model.setFactory(gear, "assembling-machine-1")
    ModelCompute.update(standard)
    root.products["iron-gear-wheel"].input = 2
    ModelCompute.update(standard)
    storage.compat_standard = Converter.write(standard)
end)
