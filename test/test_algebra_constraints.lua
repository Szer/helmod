local function refinery()
    local model = Model.newModel()
    local block, row = ModelBuilder.addRecipeIntoProductionBlock(model, model.block_root, "advanced-oil-processing", "recipe")
    block.solver = false
    ModelCompute.update(model)
    block.products["petroleum-gas"].input = 55
    block.products["heavy-oil"].input = 50
    return model, block, row
end

return function()
    local previous = User.getParameter("solver_selected")
    local failures = {}
    for _, solver in ipairs({defines.constant.solvers.default, defines.constant.solvers.matrix}) do
        User.setParameter("solver_selected", solver)
        local function check(model, label, expected)
            ModelCompute.update(model)
            local row = Model.firstChild(model.block_root.children)
            if row.count ~= expected then
                table.insert(failures, solver .. " " .. label .. ": expected " .. expected .. " craft(s), got " .. row.count)
            end
        end

        local model, block, oil = refinery()
        local gas = {type="master", item=block.products["petroleum-gas"], side="products"}
        local heavy = {type="exclude", item=block.products["heavy-oil"], side="products"}
        check(model, "unconstrained", 2)
        ModelBuilder.updateChildContraint(oil, gas)
        check(model, "main gas", 1)
        ModelBuilder.updateChildContraint(oil, gas)
        check(model, "clear main", 2)
        ModelBuilder.updateChildContraint(oil, heavy)
        check(model, "exclude heavy oil", 1)
        ModelBuilder.updateChildContraint(oil, {type="exclude", item=gas.item, side="products"})
        check(model, "exclude both targets", 0)

        local sheet = Model.newModel()
        local root, chip = ModelBuilder.addRecipeIntoProductionBlock(sheet, sheet.block_root, "electronic-circuit", "recipe")
        chip.quality, root.by_product = "uncommon", false
        Model.setFactory(chip, "assembling-machine-3")
        ModelCompute.update(sheet)
        root.ingredients["iron-plate#uncommon"].input = 2
        root.ingredients["copper-cable#uncommon"].input = 3
        chip.contraints = {["copper-cable"]={type="master", name="copper-cable"}}
        check(sheet, "ignore another quality", 2)
        ModelBuilder.updateChildContraint(chip, {type="master", item=root.ingredients["copper-cable#uncommon"], side="ingredients"})
        check(sheet, "main uncommon input", 1)

        local legacy, _, row = refinery()
        row.contraint = {type="master", name="petroleum-gas"}
        local imported = Model.newModel()
        ModelBuilder.copyModel(imported, assert(Converter.read(Converter.write(legacy))))
        check(legacy, "single saved constraint", 1)
        check(imported, "single imported constraint", 1)
        ModelBuilder.updateChildContraint(row, gas)
        check(legacy, "clear legacy main", 2)
        local cleared = Model.newModel()
        ModelBuilder.copyModel(cleared, assert(Converter.read(Converter.write(legacy))))
        check(cleared, "reimport cleared main", 2)

        local mixed, _, old = refinery()
        old.contraint = {type="exclude", name="heavy-oil"}
        old.contraints = {["heavy-oil"]={name="heavy-oil", type="master"}}
        check(mixed, "current map takes precedence", 2)
        old.contraints = {}
        check(mixed, "cleared map takes precedence", 2)
    end
    User.setParameter("solver_selected", previous)
    assert(#failures == 0, table.concat(failures, "\n"))
end
