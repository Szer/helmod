local checkGenerator = require "test_generator_spent_fluid"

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

---@param model ModelData
local function checkSheetTools(model)
    local source, rootTarget, otherCategory, nestedTarget
    for _, row in pairs(model.block_root.children) do
        if Model.isBlock(row) then
            nestedTarget = Model.firstChild(row.children)
        elseif row.name == "copper-plate" then
            otherCategory = row
        elseif row.factory.modules[1] then
            source = row
        else
            rootTarget = row
        end
    end
    assert(source and rootTarget and nestedTarget and otherCategory, "module test sheet structure")
    User.setParameter("default_beacon_mode", "category")
    ModelBuilder.setFactoryModuleLine(model, source)
    ModelBuilder.setBeaconModuleLine(model, source)
    for _, target in ipairs({nestedTarget, rootTarget}) do
        local module = target.factory.modules[1]
        assert(module and module.name == "speed-module" and module.amount == 2 and module.quality == "uncommon",
            "sheet-wide factory modules must reach " .. target.id)
        local beacon = target.beacons[1]
        local effect = beacon.modules[1]
        assert(effect and effect.name == "efficiency-module" and effect.quality == "uncommon" and effect.amount == 1,
            "sheet-wide beacon modules must reach " .. target.id)
        assert(beacon.combo == 1, "copying modules preserves the target beacon layout")
    end

    ModelBuilder.setBeaconLine(model, source)
    for _, target in ipairs({rootTarget, nestedTarget}) do
        local beacon = target.beacons[1]
        assert(beacon.quality == "rare" and beacon.combo == 4 and beacon.per_factory == 0.5 and beacon.per_factory_constant == 1,
            "sheet-wide beacon layout must reach " .. target.id)
        assert(beacon.modules[1].name == "efficiency-module")
    end
    assert(next(otherCategory.factory.modules) == nil and next(otherCategory.beacons[1].modules) == nil,
        "sheet tools respect the recipe category")
    ModelCompute.updateNow(model)
end

script.on_nth_tick(1, function()
    Player.set{name="Test", index=1, force=game.forces.player, mod_settings=settings.global, admin=true}
    checkSheet(storage.models[storage.compat_sheet])
    local stale = Model.newModel()
    ModelBuilder.copyModel(stale, assert(Converter.read(storage.compat_stale_export)))
    for _, sheet in ipairs({storage.models[storage.compat_stale_id], stale}) do
        ModelCompute.updateNow(sheet)
        local block = sheet.block_root
        local gear = Model.firstChild(block.children)
        assert(gear.factory.name ~= "chemical-plant" and gear.factory.quality == "uncommon", "repair stale gear machine")
        assert(block.products["iron-gear-wheel"].input == 3 and block.products["iron-gear-wheel"].amount == 3)
        assert(block.ingredients["iron-plate"].amount == 6)
    end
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
    checkSheetTools(storage.models[storage.compat_modules_sheet])
    local modules = assert(Converter.read(storage.compat_modules_export))
    local importedModules = Model.newModel()
    importedModules.time = modules.time
    ModelBuilder.copyModel(importedModules, modules)
    checkSheetTools(importedModules)
    for _, sample in ipairs(storage.compat_power) do
        local pasted = Model.newModel()
        ModelBuilder.copyModel(pasted, assert(Converter.read(sample.export)))
        for _, sheet in ipairs({storage.models[sample.id], pasted}) do
            ModelCompute.updateNow(sheet)
            assert(sheet.with_energy == sample.expected, "preserve sheet electricity setting")
            local power = sheet.block_root.ingredients.energy
            assert((power and power.amount or 0) == (sample.expected and 155000 or 0), "power demand")
        end
    end
    local blank = Model.newModel()
    blank.with_energy = nil
    local pasted = Model.newModel()
    ModelBuilder.copyModel(pasted, assert(Converter.read(Converter.write(blank))))
    assert(pasted.with_energy == false, "an ambiguous text import uses the upstream default")
    local battery = Model.newModel()
    ModelBuilder.copyModel(battery, assert(Converter.read(storage.compat_battery_export)))
    assert(battery.with_energy == false, "an accumulator input alone cannot identify linked machine demand")
    local fixed = assert(Converter.read(storage.compat_fixed.export))
    local importedFixed = Model.newModel()
    importedFixed.time = fixed.time
    ModelBuilder.copyModel(importedFixed, fixed)
    local savedFixed = assert(storage.models[storage.compat_fixed.id])
    local oil = Model.newModel()
    ModelBuilder.copyModel(oil, assert(Converter.read(storage.compat_oil_export)))
    local previous = User.getParameter("solver_selected")
    for _, solver in ipairs({defines.constant.solvers.default, defines.constant.solvers.matrix}) do
        User.setParameter("solver_selected", solver)
        for _, sheet in ipairs({savedFixed, importedFixed}) do
            ModelCompute.updateNow(sheet)
            local block = sheet.block_root
            assert(block.by_factory and sheet.time == 60 and Model.firstChild(block.children).factory.input == 2.5)
            assert(block.products["iron-gear-wheel"].amount == 225 and block.ingredients["iron-plate"].amount == 450,
                solver .. " must preserve fixed production per minute")
        end
        for _, sheet in ipairs({storage.models[storage.compat_oil_id], oil}) do
            ModelCompute.updateNow(sheet)
            local root = sheet.block_root
            assert(root.products["heavy-oil"].amount == 25 and root.products["petroleum-gas"].amount == 55,
                solver .. " must keep the excluded oil output after loading or importing")
        end
    end
    User.setParameter("solver_selected", previous)
    for _, sample in ipairs({assert(storage.compat_steam), assert(storage.compat_fusion)}) do
        local saved = assert(storage.models[sample.id], "missing saved fluid plan")
        local pasted = Model.newModel()
        ModelBuilder.copyModel(pasted, assert(Converter.read(sample.export)))
        for _, sheet in ipairs({saved, pasted}) do
            ModelCompute.updateNow(sheet)
            local block = sheet.block_root
            if sample.temperature then
                local plasma = block.products["fusion-plasma"]
                assert(plasma.amount == 8 and plasma.fusion_temperature == sample.temperature, "legacy plasma supply")
                assert(block.ingredients["fluoroketone-cold"].amount == 8, "legacy coolant demand")
            else
                assert(block.products["steam#165"].amount == 60, "legacy steam target")
                assert(math.abs(block.ingredients.coal.amount - 0.45) < 1e-8, "legacy boiler fuel")
            end
        end
    end
    local generator = assert(Converter.read(storage.compat_generator_export))
    local importedGenerator = Model.newModel()
    importedGenerator.time = generator.time
    ModelBuilder.copyModel(importedGenerator, generator)
    checkGenerator(storage.models[storage.compat_generator_id], importedGenerator)
    script.on_nth_tick(1, nil)
end)
