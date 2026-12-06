local function near(actual, expected)
    assert(actual and math.abs(actual - expected) < 0.001, ("expected %g, got %s"):format(expected, tostring(actual)))
end

---@param source ModelData
local function checkConstraintSides(source)
    local sheet = Model.newModel()
    ModelBuilder.copyModel(sheet, source)
    local block = sheet.block_root
    local row = Model.firstChild(block.children)
    local old = {name="test-condensate", type="fluid", temperature=100}
    ModelBuilder.updateChildContraint(row, {type="master", side="products", item=old})
    ModelBuilder.updateChildContraint(block, {type="exclude", side="ingredients", item=old})
    ModelCompute.updateNow(sheet)
    local output = assert(row.contraints["test-condensate#70"])
    assert(output.side == "products" and output.item.temperature == 70 and row.contraints["test-condensate#100"] == nil)
    local input = assert(block.contraints["test-condensate#100"])
    assert(input.side == "ingredients" and input.item.temperature == 100 and block.contraints["test-condensate#70"] == nil)
end

-- Run generators at full electrical load and sample the isolated fluid boxes one second apart.
return function(saved, imported)
    local surface = game.surfaces[1]
    local rigs = {}
    local function entity(name, x, y)
        return assert(surface.create_entity{name=name, position={x, y}, force="player"})
    end
    for index, name in ipairs({"test-condenser", "test-fluid-return", "test-no-outlet", "steam-engine", "test-capped-return", "test-scaled-return", "test-burning-return", "test-empty-return"}) do
        local x = 20 * index
        local engine = entity(name, x, 0)
        local fluid = (name == "steam-engine" or name == "test-empty-return") and "steam" or "test-exhaust-steam"
        engine.set_fluid(1, {name=fluid, temperature=165, amount=180})
        entity("substation", x + 3, 0)
        local load = entity("electric-energy-interface", x + 6, 0)
        load.power_production = 0
        load.power_usage = 1000000
        rigs[index] = {engine=engine, fluid=fluid}
    end
    local function output(engine)
        if engine.fluids_count > 1 then return engine.get_fluid(2) end
    end
    script.on_nth_tick(60, function()
        for _, rig in ipairs(rigs) do
            local engine = rig.engine
            local out = output(engine)
            local amount = out and out.amount or 0
            if rig.input == nil then
                rig.input = engine.get_fluid(1).amount
                rig.output = amount
            else
                rig.flow = rig.input - engine.get_fluid(1).amount
                rig.spent = amount - rig.output
                rig.power = engine.energy_generated_last_tick * 60
                rig.temperature = out and out.temperature
                log(("%s: %.3f in, %.3f out at %s C, %.0f W"):format(engine.name, rig.flow, rig.spent, tostring(rig.temperature), rig.power))
            end
        end
        if rigs[1].flow == nil then return end
        Player.set{name="Test", index=1, force=game.forces.player, mod_settings=settings.global, admin=true}
        local function check(model, rig)
            ModelCompute.updateNow(model)
            local root = model.block_root
            local row = Model.firstChild(root.children)
            near(row.factory.count, 1)
            near(root.products.energy.amount, rig.power)
            near(root.ingredients[rig.fluid .. "#165"].amount, rig.flow)
            local returned
            for _, product in pairs(root.products) do
                if product.type == "fluid" then
                    assert(product.name == "test-condensate")
                    returned = product
                end
            end
            near(returned and returned.amount or 0, rig.spent)
            if returned then near(returned.temperature, rig.temperature) end
        end
        near(rigs[1].flow, 30)
        near(rigs[1].power, 900000)
        near(rigs[1].spent, 7.5)
        check(saved, rigs[1])
        check(imported, rigs[1])
        checkConstraintSides(saved)
        if storage.compat_condensate_export then
            local targeted = Model.newModel()
            ModelBuilder.copyModel(targeted, assert(Converter.read(storage.compat_condensate_export)))
            for _, sheet in ipairs({storage.models[storage.compat_condensate_id], targeted}) do
                check(sheet, rigs[1])
                local root = sheet.block_root
                near(root.products["test-condensate#70"].input, 7.5)
                assert(Model.firstChild(root.children).contraints["test-condensate#70"].type == "master")
            end
        end
        if storage.compat_mixed_export then
            local mixed = Model.newModel()
            ModelBuilder.copyModel(mixed, assert(Converter.read(storage.compat_mixed_export)))
            ModelCompute.updateNow(mixed)
            local outputs = mixed.block_root.products
            assert(outputs["test-condensate#40"].input == nil and outputs["test-condensate#70"].input == nil,
                "a shared target cannot be assigned to either temperature without knowing the routing")
        end
        for index = 2, #rigs do
            local rig = rigs[index]
            local model = Model.newModel()
            local root, row = ModelBuilder.addRecipeIntoProductionBlock(model, model.block_root, rig.engine.name, "energy")
            row.factory.fuel = {name=rig.fluid, temperature=165}
            ModelCompute.updateNow(model)
            root.products.energy.input = rig.power
            check(model, rig)
        end
        log("PLAN COMPATIBILITY PASSED")
        script.on_nth_tick(60, nil)
    end)
end
