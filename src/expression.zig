const std = @import("std");
const Allocator = std.mem.Allocator;
const Variable = @import("variable.zig").Variable;

/*
 * Expression: A linear combination of variables plus a constant.
 *
 * Mathematically: constant + a*x + b*y + ...
 *
 * This struct represents the left-hand side or right-hand side of a 
 * constraint. It is the primary building block for the user to 
 * define relationships.
 */
pub const Expression = struct {
    terms: std.AutoHashMap(Variable, f64),
    constant: f64,
    allocator: Allocator,

    pub fn init(allocator: Allocator) Expression {
        return .{
            .terms = std.AutoHashMap(Variable, f64).init(allocator),
            .constant = 0.0,
            .allocator = allocator,
        };
    }

    pub fn deinit(self: *Expression) void {
        self.terms.deinit();
    }

    /*
     * add_variable: Adds a term (coefficient * variable) to the expression.
     *
     * If the variable already exists, the coefficients are summed.
     */
    pub fn add_variable(self: *Expression, variable: Variable, coefficient: f64) !void {
        const entry = try self.terms.getOrPut(variable);
        if (entry.found_existing) {
            entry.value_ptr.* += coefficient;
        } else {
            entry.value_ptr.* = coefficient;
        }
    }

    /*
     * add_expression: Adds another expression to this one.
     *
     * This is used when combining constraints or simplifying formulas.
     */
    pub fn add_expression(self: *Expression, other: Expression, multiplier: f64) !void {
        self.constant += other.constant * multiplier;
        var it = other.terms.iterator();
        while (it.next()) |entry| {
            try self.add_variable(entry.key_ptr.*, entry.value_ptr.* * multiplier);
        }
    }

    pub fn add_constant(self: *Expression, constant: f64) void {
        self.constant += constant;
    }

    pub fn multiply(self: *Expression, multiplier: f64) void {
        self.constant *= multiplier;
        var it = self.terms.iterator();
        while (it.next()) |entry| {
            entry.value_ptr.* *= multiplier;
        }
    }
    
    pub fn clone(self: Expression) !Expression {
        var new_expr = Expression.init(self.allocator);
        new_expr.constant = self.constant;
        var it = self.terms.iterator();
        while (it.next()) |entry| {
            try new_expr.add_variable(entry.key_ptr.*, entry.value_ptr.*);
        }
        return new_expr;
    }
};
