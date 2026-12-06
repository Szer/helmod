local function checkModuleFormats()
    local model = Model.newModel()
    local _, row = ModelBuilder.addRecipeIntoProductionBlock(model, model.block_root, "iron-gear-wheel", "recipe")
    assert(Model.setFactory(row, "assembling-machine-2"))
    row.beacons = {}
    local beacon = Model.addBeacon(row, "beacon", "normal", 1, 1, 0)
    local factory = row.factory
    assert(ModelBuilder.setFactoryModule(row, "speed-module", 1))
    factory.modules[1].quality = "rare"
    local priority = ModelBuilder.convertModuleToPriority(factory)
    table.insert(factory.modules, {name="efficiency-module", quality="normal", amount=1})
    ModelBuilder.setModulePriority(factory, priority)
    assert(#factory.modules == 1 and factory.modules[1].quality == "rare", "stale module after replacing priorities")

    local function importedRow()
        local imported = Model.newModel()
        ModelBuilder.copyModel(imported, assert(Converter.read(Converter.write(model))))
        ModelCompute.updateNow(imported)
        return Model.firstChild(imported.block_root.children)
    end
    local modern = importedRow()
    assert(modern.factory.modules[1].quality == "rare")
    for _, machine in ipairs({factory, beacon}) do
        machine.modules = {["speed-module"]=2}
        machine.module_priority = {{name="speed-module", value=2}}
    end
    local legacy = importedRow()
    for _, machine in ipairs({legacy.factory, legacy.beacons[1]}) do
        for _, key in ipairs({"modules", "module_priority"}) do
            local module = assert(machine[key][1])
            assert(module.name == "speed-module" and module.quality == "normal" and module.amount == 2)
        end
    end
    assert(math.abs(legacy.factory.effects.speed - 1) < 1e-8, "two speed modules plus two at 150% beacon efficiency")
end

local function checkLogisticDefaults()
    for _, case in ipairs({
        {"items_logistic_belt", "belt", "transport-belt", Player.getDefaultItemLogistic},
        {"fluids_logistic_pipe", "pipe", "pump", Player.getDefaultFluidLogistic},
    }) do
        local key, kind, name, get = table.unpack(case)
        local previous = User.getParameter(key)
        User.setParameter(key, name)
        local saved = get(kind)
        assert(saved.name == name and saved.quality == "normal" and get(kind) == saved)
        User.setParameter(key, nil)
        assert(get(kind).name)
        User.setParameter(key, previous)
    end
end

return function()
    checkLogisticDefaults()
    checkModuleFormats()
end
