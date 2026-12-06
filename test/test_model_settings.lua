local function checkModuleFormats()
    local model = Model.newModel()
    local _, row = ModelBuilder.addRecipeIntoProductionBlock(model, model.block_root, "iron-gear-wheel", "recipe")
    assert(Model.setFactory(row, "assembling-machine-2"))
    assert(ModelBuilder.setFactoryModule(row, "speed-module", 1))
    local factory = row.factory
    factory.modules[1].quality = "rare"
    local priority = ModelBuilder.convertModuleToPriority(factory)
    factory.modules = {}
    ModelBuilder.setModulePriority(factory, priority)
    local module = factory.modules[1]
    assert(module.name == "speed-module" and module.quality == "rare" and module.amount == 1)
    factory.modules = {["efficiency-module"]=2}
    priority = ModelBuilder.convertModuleToPriority(factory)
    factory.modules = {}
    ModelBuilder.setModulePriority(factory, priority)
    module = factory.modules[1]
    assert(module.name == "efficiency-module" and module.quality == "normal" and module.amount == 2)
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
