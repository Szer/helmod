local RowConstraints = require "math.RowConstraints"
local TemperatureSupply = require "math.balance.TemperatureSupply"
local FactoryBalance = require "math.balance.FactoryBalance"

---@alias AlgebraSolver SolverMatrixAlgebra|SolverLinkedMatrixAlgebra

---@class SolverMatrixAlgebra : SolverMatrix
SolverMatrixAlgebra = newclass(SolverMatrix, SolverMatrix.init)

---@param matrix Matrix
---@param xrow integer
---@param invert boolean
---@return integer
function SolverMatrixAlgebra:get_col(matrix, xrow, invert)
    return RowConstraints.selectColumn(matrix, xrow, invert, matrix.parameters[xrow].by_product == 0)
end

---@param self AlgebraSolver
---@param matrix Matrix
---@param xrow integer
---@param xcol integer
---@return Matrix
function SolverMatrixAlgebra.line_compute(self, matrix, xrow, xcol)
    if matrix == nil or xrow == 0 or xcol == 0 then return matrix end
    local row = matrix.rows[xrow]
    local parameters = matrix.parameters[xrow]
    local balance = matrix.rows[#matrix.rows]
    local demand = balance[xcol]
    if demand < 0 or parameters.by_product == 0 or parameters.voider == 1 or parameters.unlinked == 1 then
        local coefficient
        if parameters.unlinked == 1 then
            coefficient = 1
        elseif parameters.temperature_transfer then
            coefficient = TemperatureSupply.quantity(parameters.temperature_transfer, balance, xcol)
        else
            coefficient = -demand / row[xcol]
        end
        local production = parameters.recipe_production
        parameters.coefficient = coefficient
        parameters.recipe_count = production * coefficient
        for column, amount in pairs(row) do
            balance[column] = balance[column] + amount * production * coefficient
        end
    end
    return matrix
end

---@param self AlgebraSolver
---@param matrix Matrix
---@param xrow integer
---@param time number Planning period in seconds
---@return Matrix
function SolverMatrixAlgebra.line_compute_by_factory(self, matrix, xrow, time)
    if matrix == nil or xrow == 0 then return matrix end
    local parameters = matrix.parameters[xrow]
    local balance = matrix.rows[#matrix.rows]
    local crafts = time * parameters.factory_count * parameters.factory_speed / parameters.recipe_energy
    parameters.coefficient = 1
    parameters.recipe_count = crafts
    for column, amount in pairs(matrix.rows[xrow]) do
        balance[column] = balance[column] + amount * crafts
    end
    return matrix
end

---@param solver AlgebraSolver
---@param matrix Matrix
---@param debug boolean
---@param runtime MatrixStep[]
---@param time number Planning period in seconds
local function solveByFactory(solver, matrix, debug, runtime, time)
    local firstFixed
    local step = 0
    for index = 1, #matrix.rows - 1 do
        if matrix.parameters[index].factory_count > 0 then
            firstFixed = firstFixed or index
            solver:add_runtime(debug, runtime, "Step " .. step, matrix, {x=-1, y=index})
            solver:line_compute_by_factory(matrix, index, time)
            step = step + 1
            -- Consumers above the first fixed row can use the supply from each subsequent factory.
            for row = firstFixed - 1, 1, -1 do
                local parameters = matrix.parameters[row]
                if parameters.factory_count == 0 then
                    local column = solver:get_col(matrix, row, true)
                    solver:add_runtime(debug, runtime, "Step " .. step, matrix, {x=column, y=row})
                    FactoryBalance.consume(matrix.rows[row], matrix.rows[#matrix.rows], parameters, column)
                    step = step + 1
                end
            end
        elseif firstFixed then
            local column = solver:get_col(matrix, index, false)
            solver:add_runtime(debug, runtime, "Step " .. step, matrix, {x=column, y=index})
            solver:line_compute(matrix, index, column)
            step = step + 1
        end
    end
end

---@param matrix Matrix
---@param debug boolean
---@param runtime MatrixStep[]
function SolverMatrixAlgebra:solve_by_demand(matrix, debug, runtime)
    for row = 1, #matrix.rows - 1 do
        local column = self:get_col(matrix, row, false)
        self:add_runtime(debug, runtime, "Step " .. (row - 1), matrix, {x=column, y=row})
        self:line_compute(matrix, row, column)
    end
end

---@param self AlgebraSolver
---@param matrix_base Matrix
---@param debug boolean
---@param by_factory boolean
---@param time number Planning period in seconds
---@return Matrix, MatrixStep[]
function SolverMatrixAlgebra.solve_matrix(self, matrix_base, debug, by_factory, time)
    if matrix_base == nil then return end
    local runtime = {}
    self:add_runtime(debug, runtime, "Initial", matrix_base)
    local matrix = self:prepare(matrix_base)
    self:add_runtime(debug, runtime, "Prepare", matrix)
    if by_factory == true then
        solveByFactory(self, matrix, debug, runtime, time)
    else
        self:solve_by_demand(matrix, debug, runtime)
    end
    self:finalize(matrix)
    self:apply_state(matrix)
    self:add_runtime(debug, runtime, "final", matrix)
    return matrix, runtime
end

return SolverMatrixAlgebra
