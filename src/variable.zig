const std = @import("std");

/*
 * Variable: The user-facing handle for a layout property.
 *
 * In Cassowary, a variable represents a value to be solved (e.g., a 
 * view's width or x-coordinate). The user interacts with these 
 * handles, while the solver maps them to internal Symbols.
 */
pub const Variable = struct {
    id: u64,

    pub fn init(id: u64) Variable {
        return .{ .id = id };
    }

    pub fn format(
        self: Variable,
        comptime fmt: []const u8,
        options: std.fmt.FormatOptions,
        writer: anytype,
    ) !void {
        _ = fmt;
        _ = options;
        try writer.print("v{}", .{self.id});
    }
};

/*
 * SymbolType: Categorizes internal solver variables.
 *
 * - External: Variables created by the user (the "real" variables).
 * - Slack: Used to turn inequalities (<=, >=) into equalities.
 * - Error: Used to represent the "distance" from a non-required constraint.
 * - Dummy: Used as a placeholder in the objective function.
 */
pub const SymbolType = enum {
    external,
    slack,
    error_var,
    dummy,
};

/*
 * Symbol: The internal "index" used within the Simplex tableau.
 *
 * The solver doesn't work directly with user Variables. Instead, it 
 * uses Symbols to represent both the user's variables and the 
 * auxiliary variables (slack, error) added during normalization.
 */
pub const Symbol = struct {
    id: u64,
    type: SymbolType,

    pub fn init(id: u64, sym_type: SymbolType) Symbol {
        return .{ .id = id, .type = sym_type };
    }

    pub fn format(
        self: Symbol,
        comptime fmt: []const u8,
        options: std.fmt.FormatOptions,
        writer: anytype,
    ) !void {
        _ = fmt;
        _ = options;
        const prefix = switch (self.type) {
            .external => "e",
            .slack => "s",
            .error_var => "err",
            .dummy => "d",
        };
        try writer.print("{}{}", .{ prefix, self.id });
    }
};
