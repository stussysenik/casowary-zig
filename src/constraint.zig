const std = @import("std");
const Expression = @import("expression.zig").Expression;

/*
 * RelationalOperator: Defines the type of relationship in a constraint.
 */
pub const RelationalOperator = enum {
    equal,
    less_than_or_equal,
    greater_than_or_equal,
};

/*
 * Strength: Standard priority levels for constraints.
 *
 * We use floating point numbers to represent strengths. This is a 
 * common optimization (used in Kiwi) to avoid the overhead of 
 * lexicographic vector comparisons while still maintaining 
 * priority order.
 */
pub const Strength = struct {
    pub const required = 1001001001.0;
    pub const strong = 1000000.0;
    pub const medium = 1000.0;
    pub const weak = 1.0;
};

/*
 * Constraint: A linear equation or inequality with an associated strength.
 *
 * Example: view.width == 100 (Strong)
 *          view.x >= 0 (Required)
 */
pub const Constraint = struct {
    id: u64,
    expression: Expression,
    operator: RelationalOperator,
    strength: f64,

    var next_id: u64 = 1;

    pub fn init(expression: Expression, operator: RelationalOperator, strength: f64) Constraint {
        const current_id = next_id;
        next_id += 1;
        return .{
            .id = current_id,
            .expression = expression,
            .operator = operator,
            .strength = @min(strength, Strength.required),
        };
    }

    pub fn deinit(self: *Constraint) void {
        self.expression.deinit();
    }
};
