local Simplex = require "math.SolverMatrixSimplex"

---@class SolverLinkedMatrixSimplex : SolverLinkedMatrix, BalancePivotSolver<Matrix>
SolverLinkedMatrixSimplex = newclass(SolverLinkedMatrix, function(base, object)
	SolverLinkedMatrix.init(base, object)
end)

-- Keep the linked matrix builder and objective handling on the receiver.
SolverLinkedMatrixSimplex.pivot = Simplex.pivot
SolverLinkedMatrixSimplex.get_pivot = Simplex.get_pivot
SolverLinkedMatrixSimplex.prepare = Simplex.prepare
SolverLinkedMatrixSimplex.line_compute = Simplex.line_compute
SolverLinkedMatrixSimplex.table_compute = Simplex.table_compute
SolverLinkedMatrixSimplex.solve_matrix = Simplex.solve_matrix
