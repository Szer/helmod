-- Runs inside the source mod so the save and exported sheet use its real formats.
script.on_init(function()
    Player.set{name="Test", index=1, force=game.forces.player, mod_settings=settings.global, admin=true}
    local custom = Model.newCustomizedRecipe()
    if custom.categories ~= nil then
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
    local stale = Model.newModel()
    local block, part = ModelBuilder.addRecipeIntoProductionBlock(stale, stale.block_root, "iron-gear-wheel", "recipe")
    ModelCompute.update(stale)
    block.products["iron-gear-wheel"].input = 3
    ModelCompute.update(stale)
    part.factory.name, part.factory.quality = "chemical-plant", "uncommon"
    storage.compat_stale_id = stale.id
    storage.compat_stale_export = Converter.write(stale)

    storage.compat_power = {}
    local function powerSheet(setting, expected)
        local power = Model.newModel()
        power.with_energy = setting
        local block, row = ModelBuilder.addRecipeIntoProductionBlock(power, power.block_root, "iron-gear-wheel", "recipe")
        Model.setFactory(row, "assembling-machine-1")
        ModelCompute.update(power)
        block.products["iron-gear-wheel"].input = 2
        ModelCompute.update(power)
        table.insert(storage.compat_power, {id=power.id, export=Converter.write(power), expected=expected})
    end
    if sheet.with_energy == nil then
        powerSheet(nil, script.mod_name == "helmod-fork")
    end
    if script.mod_name == "helmod" or sheet.with_energy ~= nil then
        powerSheet(true, true)
        powerSheet(false, false)
    end

    local battery = Model.newModel()
    battery.with_energy = false
    ModelBuilder.addRecipeIntoProductionBlock(battery, battery.block_root, "accumulator", "energy")
    local _, machine = ModelBuilder.addRecipeIntoProductionBlock(battery, battery.block_root, "iron-gear-wheel", "recipe")
    Model.setFactory(machine, "assembling-machine-1")
    ModelCompute.update(battery)
    assert(battery.block_root.ingredients.energy)
    battery.with_energy = nil
    storage.compat_battery_export = Converter.write(battery)

    Model.setFactory(gear, "assembling-machine-2")
    ModelBuilder.setFactoryModulePriority(gear, {{name="speed-module", quality="uncommon", amount=2}})
    gear.beacons = {}
    local beacon = Model.addBeacon(gear, "beacon", "rare", 4, 0.5, 1)
    ModelBuilder.setBeaconModulePriority(beacon, gear, {{name="efficiency-module", quality="uncommon", amount=1}})

    local nested = Model.newBlock(standard, gear)
    nested.parent_id = root.id
    nested.index = table_size(root.children)
    standard.blocks[nested.id] = nested
    root.children[nested.id] = nested
    for _, block in ipairs({root, nested}) do
        local _, target = ModelBuilder.addRecipeIntoProductionBlock(standard, block, gear.name, gear.type)
        Model.setFactory(target, "assembling-machine-2")
        target.beacons[1].combo = 1
    end
    ModelBuilder.addRecipeIntoProductionBlock(standard, root, "copper-plate", "recipe")
    ModelCompute.update(standard)
    storage.compat_modules_sheet = standard.id
    storage.compat_modules_export = Converter.write(standard)

    local fixed = Model.newModel()
    fixed.time = 60
    local gears, row = ModelBuilder.addRecipeIntoProductionBlock(fixed, fixed.block_root, "iron-gear-wheel", "recipe")
    gears.by_factory = true
    Model.setFactory(row, "assembling-machine-2")
    ModelBuilder.updateFactoryNumber(row, 2.5)
    ModelCompute.update(fixed)
    assert(gears.products["iron-gear-wheel"].amount == 225)
    storage.compat_fixed = {id=fixed.id, export=Converter.write(fixed)}

    local oil = Model.newModel()
    local refinery, processing = ModelBuilder.addRecipeIntoProductionBlock(oil, oil.block_root, "advanced-oil-processing", "recipe")
    ModelCompute.update(oil)
    refinery.products["petroleum-gas"].input = 55
    refinery.products["heavy-oil"].input = 50
    ModelBuilder.updateChildContraint(processing, {type="exclude", item=refinery.products["heavy-oil"]})
    ModelCompute.update(oil)
    assert(processing.count == 1)
    storage.compat_oil_id = oil.id
    storage.compat_oil_export = Converter.write(oil)

    local steam = Model.newModel()
    local boilers, boiler = ModelBuilder.addRecipeIntoProductionBlock(steam, steam.block_root, "water->steam#165", "boiler")
    Model.setFactory(boiler, "boiler", "normal", "coal")
    ModelBuilder.addRecipeIntoProductionBlock(steam, boilers, "water", "fluid")
    ModelCompute.update(steam)
    boilers.products["steam#165"].input = 60
    ModelCompute.update(steam)
    storage.compat_steam = {id=steam.id, export=Converter.write(steam)}

    local fusion = Model.newModel()
    local reactors, reactor = ModelBuilder.addRecipeIntoProductionBlock(fusion, fusion.block_root, "fusion-reactor", "energy")
    if script.mod_name == "helmod-fork" then reactor.factory.fusion_neighbours = 1 end
    ModelCompute.update(fusion)
    reactors.products["fusion-plasma"].input = 8
    ModelCompute.update(fusion)
    storage.compat_fusion = {id=fusion.id, export=Converter.write(fusion), temperature=script.mod_name == "helmod" and 1e6 or 2e6}

    local generator = Model.newModel()
    local plant, engine = ModelBuilder.addRecipeIntoProductionBlock(generator, generator.block_root, "test-condenser", "energy")
    engine.factory.fuel = {name="test-exhaust-steam", temperature=165}
    ModelCompute.update(generator)
    plant.products.energy.input = 900000
    ModelCompute.update(generator)
    storage.compat_generator_id = generator.id
    storage.compat_generator_export = Converter.write(generator)
    if script.mod_name == "helmod" then
        local targeted = Model.newModel()
        ModelBuilder.copyModel(targeted, generator)
        local root = targeted.block_root
        local old = assert(root.products["test-condensate#100"])
        root.products.energy.input = nil
        old.input = 7.5
        ModelBuilder.updateChildContraint(Model.firstChild(root.children), {type="master", item=old})
        ModelCompute.update(targeted)
        storage.compat_condensate_id = targeted.id
        storage.compat_condensate_export = Converter.write(targeted)

        local mixed = Model.newModel()
        ModelBuilder.copyModel(mixed, targeted)
        local _, warm = ModelBuilder.addRecipeIntoProductionBlock(mixed, mixed.block_root, "test-warm-condenser", "energy")
        warm.factory.fuel = {name="test-exhaust-steam", temperature=165}
        ModelCompute.update(mixed)
        storage.compat_mixed_export = Converter.write(mixed)
    end
end)
