pub const variable = @import("variable.zig");
pub const Variable = variable.Variable;

pub const expression = @import("expression.zig");
pub const Expression = expression.Expression;

pub const constraint = @import("constraint.zig");
pub const Constraint = constraint.Constraint;
pub const RelationalOperator = constraint.RelationalOperator;
pub const Strength = constraint.Strength;

pub const solver = @import("solver.zig");
pub const Solver = solver.Solver;
pub const SolverError = solver.SolverError;

test {
    _ = @import("variable.zig");
    _ = @import("expression.zig");
    _ = @import("constraint.zig");
    _ = @import("row.zig");
    _ = @import("solver.zig");
}
