---@param solver SolverMatrixAlgebra
---@param linked SolverLinkedMatrixAlgebra
---@param matrix Matrix
local function checkArithmetic(solver, linked, matrix)
    solver:line_compute_by_factory(matrix, 1, 60)
    linked:line_compute_by_factory(matrix, 1, 60)
    solver:line_compute_by_factory(matrix, 1, false) -- expect param-type-mismatch
    linked:line_compute_by_factory(matrix, 1) -- expect missing-parameter
    solver:add_runtime(true, {}, "Step", matrix, {x=1}) -- expect missing-fields
end
