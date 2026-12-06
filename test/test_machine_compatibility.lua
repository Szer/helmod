local function offers(row, name)
    for _, machine in pairs(RecipePrototype(row):getAllowedMachines()) do
        if machine.name == name then return true end
    end
    return false
end

local function addNested(model, parent, row)
    local nested = Model.newBlock(model, row)
    nested.index, nested.parent_id = table_size(parent.children), parent.id
    model.blocks[nested.id], parent.children[nested.id] = nested, nested
    return nested
end

local function checkModuleSummary()
    local model = Model.newModel()
    local root, row = ModelBuilder.addRecipeIntoProductionBlock(model, model.block_root, "iron-gear-wheel", "recipe")
    assert(Model.setFactory(row, "assembling-machine-2"))
    local module = {name="speed-module", quality="normal", amount=1}
    ModelBuilder.setFactoryModulePriority(row, {module})
    ModelCompute.updateNow(model)
    root.products["iron-gear-wheel"].input = 10
    ModelCompute.updateNow(model)
    for _, factor in ipairs({1, 3}) do
        ModelCompute.finalizeBlock(root, factor)
        for _, summary in ipairs({root.summary, root.summary_global}) do
            local count = summary.modules[Model.getQualityElementKey(module)]
            assert(count.count == 6 and count.count_limit == 6 and count.count_deep == 6 * factor, "module totals")
        end
    end
    local preference = User.getPreferenceSetting("one_block_factor_enable")
    User.setPreference("one_block_factor_enable", nil, false)
    local nested = addNested(model, root, row)
    local inner = table.deepcopy(row)
    inner.id, nested.count = "nested-gear", 3
    nested.children[inner.id] = inner
    ModelCompute.finalizeBlock(root, 1)
    User.setPreference("one_block_factor_enable", nil, preference)
    local key = Model.getQualityElementKey(module)
    assert(nested.summary_global.modules[key].count_deep == 18)
    assert(root.summary.modules[key].count_deep == 6 and root.summary_global.modules[key].count_deep == 24,
        "combine direct and repeated child modules")
end

return function()
    checkModuleSummary()
    local prototype = RecipePrototype("iron-gear-wheel", "recipe")
    local products = prototype:getQualityProducts(nil)
    local ingredients = prototype:getQualityIngredients(nil, true)
    assert(products[1].name == "iron-gear-wheel" and ingredients[1].name == "iron-plate")
    local failures = {}
    local function check(ok, message)
        if not ok then table.insert(failures, message) end
    end

    local defaults = table.deepcopy(User.getParameter("default_factory"))
    for _, case in ipairs({
        {"iron-gear-wheel", "recipe", "assembling-machine-2", "chemical-plant"},
        {"water", "fluid", "offshore-pump", "test-acid-pump"},
        {"water->steam#165", "boiler", "boiler", "test-low-target-boiler"},
        {"uranium-ore", "resource", "electric-mining-drill", "burner-mining-drill"},
        {"iron-plate", "orbit", "test-selectable-silo", "test-no-part-silo"},
        {"steam-engine", "energy", "steam-engine", "steam-turbine"},
    }) do
        local name, kind, valid, invalid = table.unpack(case)
        local model = Model.newModel()
        local root, row = ModelBuilder.addRecipeIntoProductionBlock(model, model.block_root, name, kind)
        check(offers(row, valid) and not offers(row, invalid), name .. " picker")
        check(Model.setFactory(row, valid, "rare"), name .. " valid assignment")
        if kind ~= "energy" then
            User.setDefaultFactory(row)
            local _, copy = ModelBuilder.addRecipeIntoProductionBlock(model, root, name, kind)
            check(copy.factory.name == valid and copy.factory.quality == "rare", name .. " compatible default")
            User.getDefaultFactory(row).name = invalid
            local _, other = ModelBuilder.addRecipeIntoProductionBlock(model, root, name, kind)
            check(offers(row, other.factory.name) and other.factory.quality ~= "rare", name .. " incompatible default")
            ModelBuilder.setFactoryBlock(root, row)
            check(other.factory.name == valid and other.factory.quality == "rare", name .. " bulk assignment")
        end
        check(not Model.setFactory(row, invalid, "normal") and row.factory.name == valid and row.factory.quality == "rare",
            name .. " rejected assignment must leave the machine untouched")
        row.factory.name, row.factory.quality = invalid, "uncommon"
        local ok, result = pcall(ModelCompute.updateNow, model)
        if not ok then table.insert(failures, name .. " " .. result) end
        check(ok and not row.unbuildable and offers(row, row.factory.name) and row.factory.quality == "uncommon",
            name .. " repair on recalculation")
    end
    local model = Model.newModel()
    local root, cargo = ModelBuilder.addRecipeIntoProductionBlock(model, model.block_root, "iron-plate", "orbit")
    check(not offers(cargo, "orbit-test-silo"), "hidden silo in picker")
    cargo.factory.name = "orbit-test-silo"
    ModelCompute.updateNow(model)
    check(cargo.factory.name == "orbit-test-silo" and not cargo.unbuildable, "retain a working hidden silo")
    local _, gear = ModelBuilder.addRecipeIntoProductionBlock(model, root, "iron-gear-wheel", "recipe")
    local original = gear.factory.name
    ModelBuilder.setFactoryLine(model, cargo)
    check(gear.factory.name == original, "bulk assignment across incompatible categories")

    local _, other = ModelBuilder.addRecipeIntoProductionBlock(model, root, "copper-plate", "orbit")
    local nested = addNested(model, root, cargo)
    local _, inner = ModelBuilder.addRecipeIntoProductionBlock(model, nested, "steel-plate", "orbit")
    assert(Model.setFactory(cargo, "orbit-test-burner", "rare", "uranium-fuel-cell", "uncommon"))
    ModelBuilder.setFactoryBlock(root, cargo)
    check(other.factory.fuel_quality == "uncommon" and inner.factory.name ~= cargo.factory.name, "block fuel and scope")
    ModelBuilder.setFactoryLine(model, cargo)
    ModelCompute.updateNow(model)
    for _, target in ipairs({other, inner}) do
        local factory = target.factory
        check(factory.name == cargo.factory.name and factory.quality == "rare"
            and factory.fuel == "uranium-fuel-cell" and factory.fuel_quality == "uncommon", "sheet fuel quality")
        local prototype = RecipePrototype(target)
        local function contains(items, name)
            for _, item in pairs(items) do
                if item.name == name and item.quality == "uncommon" then return true end
            end
        end
        check(contains(prototype:getQualityIngredients(target), "uranium-fuel-cell"), "fuel ingredient")
        check(contains(prototype:getQualityProducts(target), "depleted-uranium-fuel-cell"), "spent fuel")
    end

    local _, restricted = ModelBuilder.addRecipeIntoProductionBlock(model, root, "test-restricted-gear", "recipe")
    for _, row in ipairs({gear, restricted}) do
        assert(Model.setFactory(row, "assembling-machine-2"))
        row.beacons = {Model.newBeacon("beacon")}
    end
    ModelBuilder.setBeaconModulePriority(gear.beacons[1], gear, {{name="speed-module", quality="normal", amount=1}})
    assert(gear.beacons[1].modules[1])
    ModelBuilder.setBeaconModuleBlock(root, gear)
    check(not next(restricted.beacons[1].modules), "modules-only copy must respect the receiving recipe")
    ModelBuilder.setBeaconBlock(root, gear)
    check(not next(restricted.beacons[1].modules), "full beacon copy must respect the receiving recipe")
    User.setParameter("default_factory", defaults)
    assert(#failures == 0, table.concat(failures, "\n"))
end
