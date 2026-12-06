local function checkFixedFactories(solver)
    local matrix = Matrix()
    matrix.columns = {{key="gear"}, {key="plate"}, {key="ore"}}
    matrix.objectives = {gear={value=3}}
    matrix.rows = {{1,-2,0}, {0,1,-1}, {0,1,-2}, {0,0,1}}
    for index in ipairs(matrix.rows) do
        matrix.headers[index] = {}
        matrix.parameters[index] = MatrixRowParameters()
    end
    local first, second = matrix.parameters[2], matrix.parameters[3]
    first.factory_count, first.factory_speed, first.recipe_energy = 1.5, 1.25, 2.5
    second.factory_count, second.recipe_energy = 0.5, 2
    first.recipe_production = 0.5

    local result, steps = solver:solve_matrix(matrix, true, true, 10)
    for i, expected in ipairs({5, 7.5, 2.5, 12.5}) do
        assert(result.parameters[i].recipe_count == expected, "crafts in row " .. i)
        assert(matrix.parameters[i].recipe_count == 0, "solving changed the source")
    end
    assert(result.parameters[2].coefficient == 1 and result.parameters[3].coefficient == 1)
    local net = result.rows[5]
    assert(net[1] == 5 and net[2] == 0 and net[3] == 0, "restore target and balance intermediates")
    assert(result.states[1] == 1 and result.states[2] == 2 and result.states[3] == 2)
    assert(#steps == 8 and steps[2].matrix.rows[5][1] == -3, "initial demand")
    assert(steps[3].pivot.x == -1 and steps[3].pivot.y == 2, "fixed machine step")
    assert(steps[4].matrix.rows[5][2] == 7.5 and steps[6].matrix.rows[5][2] == 2.5, "supply before each consumer pass")
    assert(steps[8].matrix.rows[5][1] == 5 and steps[8].matrix ~= result, "independent final snapshot")
    local repeated, quiet = solver:solve_matrix(matrix, false, true, 10)
    assert(#quiet == 0 and repeated.rows[5][1] == 5, "repeat without debug")
end

local function checkObjectives(solver, linked)
    local matrix = Matrix()
    matrix.columns = {{key="plate"}, {key="plate"}, {key="ore"}}
    matrix.objectives = {plate={value=7}}
    matrix.rows = {{2, 2, -3}}
    matrix.headers = {{}}
    matrix.parameters = {MatrixRowParameters()}
    matrix.parameters[1].recipe_production = 0.5
    local result = solver:solve_matrix(matrix, false, false, 1)
    assert(result.objective_values[1] == 7 and result.objective_values[2] == (linked and 0 or 7))
    assert(result.parameters[1].coefficient == 3.5 and result.parameters[1].recipe_count == 1.75)
    assert(result.rows[2][1] == 3.5 and result.rows[2][2] == 3.5 and result.rows[2][3] == -5.25)
    assert(not matrix.objectives.plate.used and #matrix.rows == 1, "source objective must remain reusable")
end

local function checkReturns(solver)
    for _, byProduct in ipairs({true, false}) do
        for _, case in ipairs({
            {"recipe", 2, 2, 2}, {"recipe", 3, 2, 1}, {"recipe", 0, 0, 1},
            {"energy", 3, 2, 2}, {"resource", 3, 2, 2},
        }) do
            local kind, output, input, columns = table.unpack(case)
            local model = Model.newModel()
            local block = model.block_root
            block.by_product = byProduct
            local child = Model.newBlock(model, {name="iron-plate", type=kind})
            child.index, child.type = 1, kind
            child.products = {{type="item", name="iron-plate", amount=output}}
            child.ingredients = {{type="item", name="iron-plate", amount=input}}
            block.children[child.id] = child
            local matrix = solver:get_block_matrix(block, {})
            assert(#matrix.columns == columns and matrix.columns[1].is_ingredient == (not byProduct))
            if columns == 2 then
                assert(matrix.rows[1][1] == (byProduct and output or input))
                assert(matrix.rows[1][2] == -(byProduct and input or output))
            else
                assert(matrix.rows[1][1] == (byProduct and output - input or input - output))
            end
        end
    end
end

local function checkLabs()
    local previous = User.getParameter("solver_selected")
    local failures = {}
    for _, solver in ipairs({defines.constant.solvers.default, defines.constant.solvers.matrix}) do
        User.setParameter("solver_selected", solver)
        for _, simplex in ipairs({false, true}) do
            for _, lab in ipairs({"lab", "biolab", "test-burner-lab"}) do
                local model = Model.newModel()
                local block, row = ModelBuilder.addRecipeIntoProductionBlock(model, model.block_root, "automation", "technology")
                local power = lab == "test-burner-lab" and "uranium-fuel-cell" or "energy"
                assert(Model.setFactory(row, lab, "normal", power ~= "energy" and power or nil))
                model.with_energy, block.solver = true, simplex
                ModelCompute.updateNow(model)
                block.products.automation.input = 10
                ModelCompute.updateNow(model)
                local expected = lab == "lab" and 10 or 5
                local pack = "automation-science-pack"
                local inputs = RecipePrototype(row):getQualityIngredients(row, true)
                local seen = {}
                for _, input in pairs(inputs) do
                    if input.name == pack or input.name == power then
                        seen[input.name] = true
                        local amount = input.name == pack and expected or input.amount * 10
                        local product = Product(input)
                        if block.ingredients[input.name].amount ~= amount or product:countIngredient(row) ~= amount
                            or product:countDeepIngredient(row) ~= amount or product:countLimitIngredient(row) ~= amount then
                            table.insert(failures, solver .. " simplex=" .. tostring(simplex) .. " " .. lab .. " " .. input.name)
                        end
                    end
                end
                assert(seen[pack] and seen[power])
            end
        end
    end
    User.setParameter("solver_selected", previous)
    assert(#failures == 0, table.concat(failures, ", "))
end

return function()
    for _, linked in ipairs({false, true}) do
        local solver = linked and SolverLinkedMatrixAlgebra() or SolverMatrixAlgebra()
        checkReturns(solver)
        checkFixedFactories(solver)
        checkObjectives(solver, linked)
    end
    checkLabs()
end
