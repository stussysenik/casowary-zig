const std = @import("std");
const Allocator = std.mem.Allocator;
const Symbol = @import("variable.zig").Symbol;

/*
 * Row: A linear expression used within the solver's tableau.
 *
 * Each row in the tableau represents a basic variable (the variable 
 * the row is "for") expressed as a linear combination of 
 * non-basic variables.
 *
 * Row = constant + sum(coefficient * non-basic_symbol)
 */
pub const Row = struct {
    cells: std.AutoHashMap(Symbol, f64),
    constant: f64,
    allocator: Allocator,

    pub fn init(allocator: Allocator) Row {
        return .{
            .cells = std.AutoHashMap(Symbol, f64).init(allocator),
            .constant = 0.0,
            .allocator = allocator,
        };
    }

    pub fn deinit(self: *Row) void {
        self.cells.deinit();
    }

    /*
     * add_symbol: Adds a coefficient to an existing symbol or inserts it.
     */
    pub fn add_symbol(self: *Row, symbol: Symbol, coefficient: f64) !void {
        const entry = try self.cells.getOrPut(symbol);
        if (entry.found_existing) {
            entry.value_ptr.* += coefficient;
            if (std.math.approxEqAbs(f64, entry.value_ptr.*, 0.0, 1e-9)) {
                _ = self.cells.remove(symbol);
            }
        } else if (!std.math.approxEqAbs(f64, coefficient, 0.0, 1e-9)) {
            entry.value_ptr.* = coefficient;
        }
    }

    /*
     * insert_row: Adds the entire content of another row to this row.
     */
    pub fn insert_row(self: *Row, other: Row, multiplier: f64) !void {
        self.constant += other.constant * multiplier;
        var it = other.cells.iterator();
        while (it.next()) |entry| {
            try self.add_symbol(entry.key_ptr.*, entry.value_ptr.* * multiplier);
        }
    }

    /*
     * substitute: Replaces a symbol in this row with an expression (another row).
     *
     * This is the fundamental step in pivoting. If we know x = 2y + 3, 
     * and this row contains 5x, we replace 5x with 5(2y + 3) = 10y + 15.
     */
    pub fn substitute(self: *Row, symbol: Symbol, other: Row) !void {
        const coefficient = self.cells.get(symbol) orelse return;
        _ = self.cells.remove(symbol);
        try self.insert_row(other, coefficient);
    }

    /*
     * solve_for: Rearranges the row to solve for the given symbol.
     *
     * Example: If the row is 0 = 5 + 2x + 3y, and we solve for x:
     *          -2x = 5 + 3y  =>  x = -2.5 - 1.5y
     *
     * The row is modified in place to represent the new expression.
     */
    pub fn solve_for(self: *Row, symbol: Symbol) void {
        const coefficient = self.cells.get(symbol) orelse return;
        _ = self.cells.remove(symbol);
        const inv_coeff = -1.0 / coefficient;
        self.constant *= inv_coeff;
        var it = self.cells.iterator();
        while (it.next()) |entry| {
            entry.value_ptr.* *= inv_coeff;
        }
    }

    /*
     * coefficient_for: Returns the coefficient of a symbol in this row.
     */
    pub fn coefficient_for(self: Row, symbol: Symbol) f64 {
        return self.cells.get(symbol) orelse 0.0;
    }
};
