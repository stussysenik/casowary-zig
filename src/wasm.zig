const std = @import("std");
const root = @import("root.zig");
const Solver = root.Solver;
const Variable = root.Variable;
const Expression = root.Expression;
const Constraint = root.Constraint;
const Strength = root.Strength;

var gpa = std.heap.GeneralPurposeAllocator(.{}){};
const allocator = gpa.allocator();

// --- Memory Management ---

export fn wasm_alloc(size: usize) ?[*]u8 {
    const buf = allocator.alloc(u8, size) catch return null;
    return buf.ptr;
}

export fn wasm_free(ptr: [*]u8, size: usize) void {
    allocator.free(ptr[0..size]);
}

// --- Solver Lifecycle ---

export fn solver_create() ?*Solver {
    const solver = allocator.create(Solver) catch return null;
    solver.* = Solver.init(allocator);
    return solver;
}

export fn solver_destroy(solver: *Solver) void {
    solver.deinit();
    allocator.destroy(solver);
}

// --- Variable & Expression Building ---

export fn variable_create(id: u64) Variable {
    return Variable{ .id = id };
}

export fn expression_create() ?*Expression {
    const expr = allocator.create(Expression) catch return null;
    expr.* = Expression.init(allocator);
    return expr;
}

export fn expression_destroy(expr: *Expression) void {
    expr.deinit();
    allocator.destroy(expr);
}

export fn expression_add_term(expr: *Expression, var_id: u64, coeff: f64) i32 {
    expr.add_variable(Variable{ .id = var_id }, coeff) catch return -1;
    return 0;
}

export fn expression_set_constant(expr: *Expression, constant: f64) void {
    expr.constant = constant;
}

// --- Constraint Management ---

export fn solver_add_constraint(
    solver: *Solver,
    expr: *Expression,
    op_index: i32,
    strength: f64,
    constraint_id: u64,
) i32 {
    const op: root.RelationalOperator = switch (op_index) {
        0 => .less_than_or_equal,
        1 => .equal,
        2 => .greater_than_or_equal,
        else => return -2,
    };

    // Note: Constraint.init normally creates a new expression.
    // We'll manually construct it to avoid extra clones if possible,
    // but root.zig likely expects ownership or copy.
    const cn = Constraint{
        .id = constraint_id,
        .expression = expr.*, // Move ownership
        .operator = op,
        .strength = strength,
    };

    solver.add_constraint(cn) catch return -1;
    
    // We destroy the Expression wrapper but not the internal terms 
    // because they are now owned by the solver's row.
    allocator.destroy(expr); 
    return 0;
}

export fn solver_remove_constraint(solver: *Solver, constraint_id: u64) i32 {
    // We need a dummy constraint with the correct ID to remove it.
    // The solver only uses the ID to look up the tags.
    const cn = Constraint{
        .id = constraint_id,
        .expression = undefined,
        .operator = .equal,
        .strength = 0,
    };
    solver.remove_constraint(cn) catch return -1;
    return 0;
}

// --- Edit Variables ---

export fn solver_add_edit_variable(solver: *Solver, var_id: u64, strength: f64) i32 {
    solver.add_edit_variable(Variable{ .id = var_id }, strength) catch return -1;
    return 0;
}

export fn solver_suggest_value(solver: *Solver, var_id: u64, value: f64) i32 {
    solver.suggest_value(Variable{ .id = var_id }, value) catch return -1;
    return 0;
}

export fn solver_remove_edit_variable(solver: *Solver, var_id: u64) i32 {
    solver.remove_edit_variable(Variable{ .id = var_id }) catch return -1;
    return 0;
}

// --- Querying ---

export fn solver_get_value(solver: *Solver, var_id: u64) f64 {
    return solver.fetch_variable_value(Variable{ .id = var_id });
}
