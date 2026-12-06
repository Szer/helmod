local Algebra = require "math.SolverMatrixAlgebra"
local RowConstraints = require "math.RowConstraints"

---@class SolverLinkedMatrixAlgebra : SolverLinkedMatrix
SolverLinkedMatrixAlgebra = newclass(SolverLinkedMatrix, SolverLinkedMatrix.init)

SolverLinkedMatrixAlgebra.line_compute = Algebra.line_compute
SolverLinkedMatrixAlgebra.line_compute_by_factory = Algebra.line_compute_by_factory
SolverLinkedMatrixAlgebra.solve_matrix = Algebra.solve_matrix

-- A linked output can also supply the primary output. Remove only production
-- that the whole group can spare after accounting for each of its products.
---@param matrix Matrix
---@param first integer
---@param last integer
local function trimLinkedSurplus(matrix, first, last)
    local balance = matrix.rows[#matrix.rows]
    for i = first, last do
        local row, params = matrix.rows[i], matrix.parameters[i]
        if params.recipe_count > 0 and params.contraints == nil and params.unlinked ~= 1 then
            local reduction = params.recipe_count
            for col, amount in ipairs(row) do
                if amount > 0 then
                    reduction = math.min(reduction, balance[col] / amount)
                end
            end
            if reduction > 1e-8 then
                params.recipe_count = params.recipe_count - reduction
                params.coefficient = params.recipe_count / params.recipe_production
                for col, amount in ipairs(row) do
                    balance[col] = balance[col] - reduction * amount
                end
            end
        end
    end
end

-------------------------------------------------------------------------------
---Retourne la colonne
---@param matrix Matrix
---@param xrow integer
---@param invert boolean
---@param exports? table<string,boolean> Materials with a dedicated profile for this child
---@return integer
function SolverLinkedMatrixAlgebra:get_col(matrix, xrow, invert, exports)
    local parameters = matrix.parameters[xrow]
    if parameters.unlinked == 1 then return 1 end
    local linked = matrix.headers[xrow].product_linked
    local linkedKey = linked and Product(linked):getTableKey()
    parameters.pivot = RowConstraints.selectColumn(matrix, xrow, invert, parameters.consumer == 1, exports, linkedKey)
    return parameters.pivot
end

-------------------------------------------------------------------------------
---@param matrix Matrix
---@param debug boolean
---@param runtime MatrixStep[]
function SolverLinkedMatrixAlgebra:solve_by_demand(matrix, debug, runtime)
    local primary
    for row = 1, #matrix.rows - 1 do
        local header = matrix.headers[row]
        local exports = matrix.linked_exports and matrix.linked_exports[header.child_id]
        local column = self:get_col(matrix, row, false, exports)
        self:add_runtime(debug, runtime, "Step " .. (row - 1), matrix, {x=column, y=row})
        self:line_compute(matrix, row, column)
        local following = matrix.headers[row + 1]
        if not header.product_linked then
            primary = row
        elseif primary and (not following or not following.product_linked) then
            trimLinkedSurplus(matrix, primary, row)
        end
    end
end
