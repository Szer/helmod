local function checkPivot(solver)
    local matrix = {
        columns={{name="C"}, {name="ore"}, {name="plate"}},
        headers={{name="first"}, {name="second"}},
        rows={{8, -2, 4}, {6, -3, 2}, {0, 0, 7}},
        parameters={{coefficient=8}, {coefficient=6}},
    }
    local improves, column, row = solver:get_pivot(matrix)
    assert(improves and column == 3 and row == 2, "pivot coordinates")
    local step = solver:pivot(matrix, row, column)
    assert(step.headers[2].name == "plate" and step.columns[3].name == "second")
    for i, expected in ipairs({{-4, 4, 0}, {3, -1.5, 1}, {-21, 10.5, 0}}) do
        for j, value in ipairs(expected) do assert(step.rows[i][j] == value, "pivot cell " .. i .. "," .. j) end
    end
    assert(matrix.rows[1][1] == 8 and matrix.headers[2].name == "second", "pivot mutated the source")
    matrix.rows[1][2], matrix.rows[2][2] = -5e-9, 0
    assert(solver:pivot(matrix, row, column).rows[1][2] == 0)
    assert(solver:pivot(matrix, row, column, true).rows[1][2] == -5e-9)
end

local function checkObjectives(solver, linked)
    local matrix = Matrix()
    matrix.columns = {{name="first", key="plate"}, {name="second", key="plate"}}
    matrix.objectives = {plate={value=7}}
    matrix.headers = {{name="smelt"}}
    matrix.parameters = {MatrixRowParameters()}
    matrix.rows = {{1, 1}}
    local prepared = solver:prepare(matrix)
    local objective = prepared.rows[#prepared.rows]
    assert(objective[2] == 7 and objective[3] == (linked and 0 or 7), "repeated objective")
    assert(not matrix.objectives.plate.used, "preparation mutated the source objective")
end

local function checkPlan(mode)
    User.setParameter("solver_selected", mode)
    local model = Model.newModel()
    local block = model.block_root
    block.solver = true
    local _, circuits = ModelBuilder.addRecipeIntoProductionBlock(model, block, "electronic-circuit", "recipe")
    Model.setFactory(circuits, "assembling-machine-1")
    ModelCompute.updateNow(model)
    block.products["electronic-circuit"].input = 10.5
    ModelCompute.updateNow(model)
    assert(circuits.count == 10.5 and block.ingredients["copper-cable"].amount == 31.5, mode .. " supplied cable")

    local _, cable = ModelBuilder.addRecipeIntoProductionBlock(model, block, "copper-cable", "recipe")
    Model.setFactory(cable, "assembling-machine-1")
    ModelCompute.updateNow(model)
    for _, demand in ipairs({10.5, 3, 10.5}) do
        block.products["electronic-circuit"].input = demand
        ModelCompute.updateNow(model)
        assert(circuits.count == demand and cable.count == demand * 1.5, mode .. " crafts")
        assert(block.ingredients["iron-plate"].amount == demand, mode .. " iron")
        assert(block.ingredients["copper-plate"].amount == demand * 1.5, mode .. " copper")
        assert(block.products["copper-cable"].amount == 0, mode .. " internal balance")
    end
end

return function()
    local previous = User.getParameter("solver_selected")
    for _, mode in ipairs({defines.constant.solvers.default, defines.constant.solvers.matrix}) do
        local linked = mode == defines.constant.solvers.default
        local solver = linked and SolverLinkedMatrixSimplex() or SolverMatrixSimplex()
        checkPivot(solver)
        checkObjectives(solver, linked)
        checkPlan(mode)
    end
    User.setParameter("solver_selected", previous)
end
