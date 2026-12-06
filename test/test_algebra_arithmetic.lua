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

return function()
    for _, linked in ipairs({false, true}) do
        local solver = linked and SolverLinkedMatrixAlgebra() or SolverMatrixAlgebra()
        checkFixedFactories(solver)
        checkObjectives(solver, linked)
    end
end
