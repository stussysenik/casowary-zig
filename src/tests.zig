const std = @import("std");
const cassowary = @import("root.zig");
const Variable = cassowary.Variable;
const Expression = cassowary.Expression;
const Constraint = cassowary.Constraint;
const Strength = cassowary.Strength;
const Solver = cassowary.Solver;

test "simple equality" {
    const allocator = std.testing.allocator;
    var solver = Solver.init(allocator);
    defer solver.deinit();

    const x = Variable.init(1);
    const y = Variable.init(2);

    // x == 10
    {
        var expr = Expression.init(allocator);
        try expr.add_variable(x, 1.0);
        try expr.add_constant(-10.0);
        const c = Constraint.init(expr, .equal, Strength.required);
        try solver.add_constraint(c);
    }

    // y == x + 5
    {
        var expr = Expression.init(allocator);
        try expr.add_variable(y, 1.0);
        try expr.add_variable(x, -1.0);
        try expr.add_constant(-5.0);
        const c = Constraint.init(expr, .equal, Strength.required);
        try solver.add_constraint(c);
    }

    try std.testing.expectEqual(@as(f64, 10.0), solver.fetch_variable_value(x));
    try std.testing.expectEqual(@as(f64, 15.0), solver.fetch_variable_value(y));
}

test "simple inequality" {
    const allocator = std.testing.allocator;
    var solver = Solver.init(allocator);
    defer solver.deinit();

    const x = Variable.init(1);

    // x <= 100
    {
        var expr = Expression.init(allocator);
        try expr.add_variable(x, 1.0);
        try expr.add_constant(-100.0);
        const c = Constraint.init(expr, .less_than_or_equal, Strength.required);
        try solver.add_constraint(c);
    }

    // x >= 50
    {
        var expr = Expression.init(allocator);
        try expr.add_variable(x, 1.0);
        try expr.add_constant(-50.0);
        const c = Constraint.init(expr, .greater_than_or_equal, Strength.required);
        try solver.add_constraint(c);
    }

    // x == 200 (Weak) -> Should be capped by x <= 100
    {
        var expr = Expression.init(allocator);
        try expr.add_variable(x, 1.0);
        try expr.add_constant(-200.0);
        const c = Constraint.init(expr, .equal, Strength.weak);
        try solver.add_constraint(c);
    }

    try std.testing.expectEqual(@as(f64, 100.0), solver.fetch_variable_value(x));
}

test "multiple variables and strengths" {
    const allocator = std.testing.allocator;
    var solver = Solver.init(allocator);
    defer solver.deinit();

    const container = Variable.init(1);
    const box = Variable.init(2);

    // container == 1000 (Required)
    {
        var expr = Expression.init(allocator);
        try expr.add_variable(container, 1.0);
        try expr.add_constant(-1000.0);
        const c = Constraint.init(expr, .equal, Strength.required);
        try solver.add_constraint(c);
    }

    // box <= container (Required)
    {
        var expr = Expression.init(allocator);
        try expr.add_variable(box, 1.0);
        try expr.add_variable(container, -1.0);
        const c = Constraint.init(expr, .less_than_or_equal, Strength.required);
        try solver.add_constraint(c);
    }

    // box == 2000 (Strong) -> Should be capped at 1000
    {
        var expr = Expression.init(allocator);
        try expr.add_variable(box, 1.0);
        try expr.add_constant(-2000.0);
        const c = Constraint.init(expr, .equal, Strength.strong);
        try solver.add_constraint(c);
    }

    try std.testing.expectEqual(@as(f64, 1000.0), solver.fetch_variable_value(box));
}

test "edit variables" {
    const allocator = std.testing.allocator;
    var solver = Solver.init(allocator);
    defer solver.deinit();

    const x = Variable.init(1);
    const y = Variable.init(2);

    // y = x * 2 (Wait, our Expression does not support x * 2 easily except by adding it twice or using coefficient in add_variable)
    // Actually, y - 2x = 0
    {
        var expr = Expression.init(allocator);
        try expr.add_variable(y, 1.0);
        try expr.add_variable(x, -2.0);
        const c = Constraint.init(expr, .equal, Strength.required);
        try solver.add_constraint(c);
    }

    try solver.add_edit_variable(x, Strength.strong);
    try solver.suggest_value(x, 10.0);
    try std.testing.expectEqual(@as(f64, 10.0), solver.fetch_variable_value(x));
    try std.testing.expectEqual(@as(f64, 20.0), solver.fetch_variable_value(y));

    try solver.suggest_value(x, 50.0);
    try std.testing.expectEqual(@as(f64, 50.0), solver.fetch_variable_value(x));
    try std.testing.expectEqual(@as(f64, 100.0), solver.fetch_variable_value(y));

    try solver.remove_edit_variable(x);
}

test "remove constraint" {
    const allocator = std.testing.allocator;
    var solver = Solver.init(allocator);
    defer solver.deinit();

    const x = Variable.init(1);

    // x <= 100
    var expr1 = Expression.init(allocator);
    try expr1.add_variable(x, 1.0);
    try expr1.add_constant(-100.0);
    const c1 = Constraint.init(expr1, .less_than_or_equal, Strength.required);
    try solver.add_constraint(c1);

    // x == 200 (Weak) -> capped by x <= 100
    var expr2 = Expression.init(allocator);
    try expr2.add_variable(x, 1.0);
    try expr2.add_constant(-200.0);
    const c2 = Constraint.init(expr2, .equal, Strength.weak);
    try solver.add_constraint(c2);

    try std.testing.expectEqual(@as(f64, 100.0), solver.fetch_variable_value(x));

    try solver.remove_constraint(c1);
    // After removing x <= 100, the weak constraint x == 200 should pull it up to 200
    try std.testing.expectEqual(@as(f64, 200.0), solver.fetch_variable_value(x));
}
