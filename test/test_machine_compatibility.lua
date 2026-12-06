local function offers(row, name)
    for _, machine in pairs(RecipePrototype(row):getAllowedMachines()) do
        if machine.name == name then return true end
    end
    return false
end

return function()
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
    User.setParameter("default_factory", defaults)
    assert(#failures == 0, table.concat(failures, "\n"))
end
