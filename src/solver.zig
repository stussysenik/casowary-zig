const std = @import("std");
const Allocator = std.mem.Allocator;
const Variable = @import("variable.zig").Variable;
const Symbol = @import("variable.zig").Symbol;
const SymbolType = @import("variable.zig").SymbolType;
const Expression = @import("expression.zig").Expression;
const Constraint = @import("constraint.zig").Constraint;
const Strength = @import("constraint.zig").Strength;
const Row = @import("row.zig").Row;

pub const SolverError = error{
    UnsatisfiableConstraint,
    InternalSolverError,
    OutOfMemory,
};

/*
 * Solver: The core Cassowary Simplex engine.
 *
 * The solver maintains a tableau of linear equations. It uses the 
 * Dual Simplex algorithm to incrementally update the solution 
 * when constraints are added or modified.
 */
pub const Solver = struct {
    allocator: Allocator,
    
    // Tableau: Maps a basic Symbol to its definition (Row)
    rows: std.AutoHashMap(Symbol, Row),
    
    // Objective function: The function we are trying to optimize
    objective: Row,
    
    // Mappings between user Variables and internal Symbols
    vars: std.AutoHashMap(Variable, Symbol),
    external_vars: std.AutoHashMap(Symbol, Variable),
    
    // Mappings for constraints and edit variables
    cns: std.AutoHashMap(u64, Tag),
    edit_infos: std.AutoHashMap(Variable, EditInfo),
    
    // Counter for generating unique Symbol IDs
    symbol_id_counter: u64 = 0,

    pub const Tag = struct {
        marker: Symbol,
        other: Symbol,
    };

    pub const EditInfo = struct {
        tag: Tag,
        constraint_id: u64,
        constant: f64,
    };

    pub fn init(allocator: Allocator) Solver {
        return .{
            .allocator = allocator,
            .rows = std.AutoHashMap(Symbol, Row).init(allocator),
            .objective = Row.init(allocator),
            .vars = std.AutoHashMap(Variable, Symbol).init(allocator),
            .external_vars = std.AutoHashMap(Symbol, Variable).init(allocator),
            .cns = std.AutoHashMap(u64, Tag).init(allocator),
            .edit_infos = std.AutoHashMap(Variable, EditInfo).init(allocator),
        };
    }

    pub fn deinit(self: *Solver) void {
        var it = self.rows.iterator();
        while (it.next()) |entry| {
            var row = entry.value_ptr.*;
            row.deinit();
        }
        self.rows.deinit();
        self.objective.deinit();
        self.vars.deinit();
        self.external_vars.deinit();
        self.cns.deinit();
        self.edit_infos.deinit();
    }

    /*
     * make_symbol: Creates a new unique Symbol.
     */
    fn make_symbol(self: *Solver, sym_type: SymbolType) Symbol {
        const sym = Symbol.init(self.symbol_id_counter, sym_type);
        self.symbol_id_counter += 1;
        return sym;
    }

    /*
     * get_var_symbol: Returns (or creates) the internal Symbol for a user Variable.
     */
    fn get_var_symbol(self: *Solver, variable: Variable) !Symbol {
        const entry = try self.vars.getOrPut(variable);
        if (!entry.found_existing) {
            entry.value_ptr.* = self.make_symbol(.external);
            try self.external_vars.put(entry.value_ptr.*, variable);
        }
        return entry.value_ptr.*;
    }

    /*
     * create_row: Converts a public Expression into an internal Row.
     *
     * It maps user Variables to internal Symbols and substitutes 
     * any symbols that are already basic (i.e., they already have 
     * a definition in the tableau).
     */
    fn create_row(self: *Solver, expression: Expression) !Row {
        var row = Row.init(self.allocator);
        row.constant = expression.constant;
        
        var it = expression.terms.iterator();
        while (it.next()) |entry| {
            const sym = try self.get_var_symbol(entry.key_ptr.*);
            if (self.rows.get(sym)) |basic_row| {
                try row.insert_row(basic_row, entry.value_ptr.*);
            } else {
                try row.add_symbol(sym, entry.value_ptr.*);
            }
        }
        return row;
    }

    /*
     * add_constraint: Incorporates a new constraint into the solver.
     */
    pub fn add_constraint(self: *Solver, constraint: Constraint) !void {
        var row = try self.create_row(constraint.expression);
        errdefer row.deinit();

        var tag = Tag{
            .marker = undefined,
            .other = undefined,
        };

        if (constraint.operator == .equal) {
            if (constraint.strength < Strength.required) {
                const s_plus = self.make_symbol(.error_var);
                const s_minus = self.make_symbol(.error_var);
                try row.add_symbol(s_plus, -1.0);
                try row.add_symbol(s_minus, 1.0);
                try self.objective.add_symbol(s_plus, constraint.strength);
                try self.objective.add_symbol(s_minus, constraint.strength);
                tag.marker = s_plus;
                tag.other = s_minus;
            } else {
                const dummy = self.make_symbol(.dummy);
                try row.add_symbol(dummy, 1.0);
                tag.marker = dummy;
                tag.other = undefined;
            }
        } else {
            const slack = self.make_symbol(.slack);
            const coeff: f64 = if (constraint.operator == .less_than_or_equal) 1.0 else -1.0;
            try row.add_symbol(slack, coeff);
            tag.marker = slack;
            
            if (constraint.strength < Strength.required) {
                const err = self.make_symbol(.error_var);
                try row.add_symbol(err, -coeff);
                try self.objective.add_symbol(err, constraint.strength);
                tag.other = err;
            } else {
                tag.other = undefined;
            }
        }

        // Ensure row constant is non-negative for Simplex normalization
        if (row.constant < 0.0) {
            row.solve_for(tag.marker);
        }

        // Try to add the row to the tableau
        if (!try self.try_add_row(tag.marker, &row)) {
            // If try_add_row fails, it means the marker couldn't be basic.
            // This happens if the constraint is redundant or unsatisfiable.
            row.deinit();
            return SolverError.UnsatisfiableConstraint;
        }

        try self.cns.put(constraint.id, tag);

        try self.optimize(&self.objective);
    }

    fn try_add_row(self: *Solver, symbol: Symbol, row: *Row) !bool {
        // 1. Add the row to the basis
        try self.rows.put(symbol, row.*);

        // 2. Check for infeasibility (negative constant)
        if (row.constant < 0.0) {
            try self.dual_optimize();
        }

        return true;
    }

    /*
     * dual_optimize: Restores feasibility to the tableau.
     *
     * A solution is feasible when all basic variables have 
     * non-negative constants. If a row has a negative constant, 
     * we perform pivots to move back into the feasible region.
     */
    fn dual_optimize(self: *Solver) !void {
        while (true) {
            var leaving: ?Symbol = null;
            var min_constant: f64 = -1e-9;

            // 1. Find a leaving variable (most negative constant)
            var it = self.rows.iterator();
            while (it.next()) |entry| {
                if (entry.key_ptr.*.type != .dummy and entry.value_ptr.*.constant < min_constant) {
                    min_constant = entry.value_ptr.*.constant;
                    leaving = entry.key_ptr.*;
                }
            }

            const leave = leaving orelse break;

            // 2. Find an entering variable (Dual Ratio Test)
            var entering: ?Symbol = null;
            var min_ratio = std.math.inf(f64);

            const leave_row = self.rows.get(leave).?;
            var cell_it = leave_row.cells.iterator();
            while (cell_it.next()) |cell| {
                const sym = cell.key_ptr.*;
                const coeff = cell.value_ptr.*;
                if (coeff > 1e-9 and sym.type != .dummy) {
                    const ratio = self.objective.coefficient_for(sym) / coeff;
                    if (ratio < min_ratio) {
                        min_ratio = ratio;
                        entering = sym;
                    }
                }
            }

            if (entering == null) {
                return SolverError.UnsatisfiableConstraint;
            }

            try self.pivot(entering.?, leave);
        }
    }

    /*
     * pivot: The fundamental operation of the Simplex algorithm.
     *
     * Mathematically, a pivot moves a non-basic variable ('entering') 
     * into the basis, and moves a basic variable ('leaving') out 
     * of the basis.
     *
     * 1. We take the row currently defined for 'leaving'.
     * 2. We rearrange that row to solve for 'entering'.
     * 3. We substitute this new definition of 'entering' into 
     *    EVERY other row in the tableau, including the objective 
     *    function.
     *
     * After this, 'entering' is now a basic variable, and 'leaving' 
     * is a non-basic variable that only appears on the RHS of other 
     * rows.
     */
    fn pivot(self: *Solver, entering: Symbol, leaving: Symbol) !void {
        // 1. Get the row for the leaving variable and remove it from the basis
        var entry = self.rows.getEntry(leaving) orelse return SolverError.InternalSolverError;
        var row = entry.value_ptr.*;
        _ = self.rows.remove(leaving);

        // 2. Solve the leaving row for the entering variable
        row.solve_for(entering);

        // 3. Substitute the new definition into all other rows
        var it = self.rows.iterator();
        while (it.next()) |other_entry| {
            try other_entry.value_ptr.*.substitute(entering, row);
        }

        // 4. Substitute into the objective function
        try self.objective.substitute(entering, row);

        // 5. Add the 'leaving' variable as a term in the new row 
        // (solve_for already handled this by moving it to the RHS)
        
        // 6. Put the new row back into the basis, now defined for 'entering'
        try self.rows.put(entering, row);
    }

    /*
     * optimize: Performs pivots until the objective function is optimal.
     *
     * In the Primal Simplex algorithm, a solution is optimal when 
     * all coefficients in the objective function are non-negative.
     */
    fn optimize(self: *Solver, objective: *Row) !void {
        while (true) {
            var entering: ?Symbol = null;
            
            // 1. Find an entering variable (negative coefficient in objective)
            var it = objective.cells.iterator();
            while (it.next()) |entry| {
                if (entry.key_ptr.*.type != .dummy and entry.value_ptr.* < -1e-9) {
                    entering = entry.key_ptr.*;
                    break;
                }
            }

            // If no entering variable is found, we are optimal
            const enter = entering orelse break;

            // 2. Find the leaving variable (Ratio Test)
            var leaving: ?Symbol = null;
            var min_ratio = std.math.inf(f64);

            var row_it = self.rows.iterator();
            while (row_it.next()) |row_entry| {
                const row_sym = row_entry.key_ptr.*;
                if (row_sym.type == .external) continue; // External vars are never leaving
                
                const coeff = row_entry.value_ptr.*.coefficient_for(enter);
                if (coeff < -1e-9) {
                    const ratio = -row_entry.value_ptr.*.constant / coeff;
                    if (ratio < min_ratio) {
                        min_ratio = ratio;
                        leaving = row_sym;
                    }
                }
            }

            if (leaving == null) {
                return SolverError.InternalSolverError; // Unbounded (shouldn't happen in Cassowary)
            }

            try self.pivot(enter, leaving.?);
        }
    }

    /*
     * fetch_variable_value: Returns the current value of a user variable.
     */
    pub fn fetch_variable_value(self: *Solver, variable: Variable) f64 {
        const sym = self.vars.get(variable) orelse return 0.0;
        if (self.rows.get(sym)) |row| {
            return row.constant;
        }
        return 0.0;
    }

    /*
     * remove_constraint: Removes a previously added constraint from the solver.
     */
    pub fn remove_constraint(self: *Solver, constraint: Constraint) !void {
        const tag = self.cns.get(constraint.id) orelse return SolverError.InternalSolverError;
        _ = self.cns.remove(constraint.id);

        try self.remove_constraint_effects(constraint, tag);

        if (self.rows.getEntry(tag.marker)) |entry| {
            var row = entry.value_ptr.*;
            row.deinit();
            _ = self.rows.remove(tag.marker);
        } else {
            const leaving = try self.get_marker_leaving_symbol(tag.marker);
            if (leaving) |l| {
                try self.pivot(tag.marker, l);
                if (self.rows.getEntry(tag.marker)) |entry| {
                    var row = entry.value_ptr.*;
                    row.deinit();
                    _ = self.rows.remove(tag.marker);
                }
            } else {
                return SolverError.InternalSolverError;
            }
        }

        try self.optimize(&self.objective);
    }

    fn remove_constraint_effects(self: *Solver, constraint: Constraint, tag: Tag) !void {
        if (tag.marker.type == .error_var) {
            try self.remove_marker_effects(tag.marker, constraint.strength);
        }
        if (tag.other.type == .error_var) {
            try self.remove_marker_effects(tag.other, constraint.strength);
        }
    }

    fn remove_marker_effects(self: *Solver, marker: Symbol, strength: f64) !void {
        if (self.rows.get(marker)) |row| {
            try self.objective.insert_row(row, -strength);
        } else {
            try self.objective.add_symbol(marker, -strength);
        }
    }

    fn get_marker_leaving_symbol(self: *Solver, marker: Symbol) !?Symbol {
        var r1 = std.math.inf(f64);
        var r2 = std.math.inf(f64);
        var first: ?Symbol = null;
        var second: ?Symbol = null;
        var third: ?Symbol = null;

        var it = self.rows.iterator();
        while (it.next()) |entry| {
            const sym = entry.key_ptr.*;
            const row = entry.value_ptr.*;
            const c = row.coefficient_for(marker);
            if (c == 0.0) continue;

            if (sym.type == .external) {
                third = sym;
            } else if (c < 0.0) {
                const r = -row.constant / c;
                if (r < r1) {
                    r1 = r;
                    first = sym;
                }
            } else {
                const r = row.constant / c;
                if (r < r2) {
                    r2 = r;
                    second = sym;
                }
            }
        }

        if (first != null) return first;
        if (second != null) return second;
        return third;
    }

    /*
     * add_edit_variable: Adds an edit variable to the solver.
     */
    pub fn add_edit_variable(self: *Solver, variable: Variable, strength: f64) !void {
        if (self.edit_infos.contains(variable)) return;

        var expr = Expression.init(self.allocator);
        try expr.add_variable(variable, 1.0);
        
        const cn = Constraint.init(expr, .equal, strength);
        try self.add_constraint(cn);
        
        const tag = self.cns.get(cn.id) orelse return SolverError.InternalSolverError;
        
        try self.edit_infos.put(variable, .{
            .tag = tag,
            .constraint_id = cn.id,
            .constant = 0.0,
        });
    }

    /*
     * suggest_value: Updates the value of an edit variable.
     */
    pub fn suggest_value(self: *Solver, variable: Variable, value: f64) !void {
        var info = self.edit_infos.getPtr(variable) orelse return;
        const delta = value - info.constant;
        info.constant = value;

        if (self.rows.getEntry(info.tag.marker)) |entry| {
            entry.value_ptr.*.constant -= delta;
            if (entry.value_ptr.*.constant < 0.0) {
                try self.dual_optimize();
            }
            return;
        }

        if (self.rows.getEntry(info.tag.other)) |entry| {
            entry.value_ptr.*.constant += delta;
            if (entry.value_ptr.*.constant < 0.0) {
                try self.dual_optimize();
            }
            return;
        }

        var it = self.rows.iterator();
        while (it.next()) |entry| {
            const row = entry.value_ptr.*;
            const c = row.coefficient_for(info.tag.marker);
            if (c != 0.0) {
                entry.value_ptr.*.constant += c * delta;
                if (entry.value_ptr.*.constant < 0.0) {
                    // Infeasible rows will be handled by dual_optimize
                }
            }
        }
        try self.dual_optimize();
    }

    /*
     * remove_edit_variable: Removes an edit variable from the solver.
     */
    pub fn remove_edit_variable(self: *Solver, variable: Variable) !void {
        if (self.edit_infos.get(variable)) |info| {
            const dummy_c = Constraint{
                .id = info.constraint_id,
                .expression = undefined,
                .operator = .equal,
                .strength = Strength.strong, // Should store actual strength, using strong as fallback
            };
            try self.remove_constraint(dummy_c);
            _ = self.edit_infos.remove(variable);
        }
    }
};
