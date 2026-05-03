# Architecture Specification: Cassowary-Zig

## 1. Modular Design (SRP)

The project is divided into specialized modules to ensure high cohesion and low coupling:

- `root.zig`: The public interface. Re-exports core types and provides the high-level `Solver`.
- `variable.zig`: Defines `Variable` (the public handle) and `Symbol` (the internal solver index).
- `expression.zig`: Logic for linear expressions ($a \cdot x + b \cdot y + c$).
- `constraint.zig`: Defines `Constraint` (Expression + Relation) and `Strength`.
- `row.zig`: The internal representation of a tableau row ($Symbol \rightarrow Coefficient$).
- `solver.zig`: The Simplex engine. Handles pivoting, feasibility, and optimization.

## 2. Core Data Structures

### Variable & Symbol
- `Variable`: A simple wrapper around a `u64` ID. Used by the user to identify layout properties (x, y, width).
- `Symbol`: Internal types: `external`, `slack`, `error`, `dummy`.

### The Row
- To match Kiwi's performance, `Row` should favor cache locality.
- **Candidate:** `std.AutoHashMap(Symbol, f64)` for ease of use.
- **Optimization:** If performance benchmarks suggest, use a sorted array of `(Symbol, f64)` pairs for small rows.

### The Solver (Tableau)
- `rows`: `std.AutoHashMap(Symbol, Row)` mapping basic variables to their expressions in terms of non-basic variables.
- `vars`: `std.AutoHashMap(Variable, f64)` storing the current values of external variables.
- `edit_vars`: Information about variables currently being modified via `suggestValue`.

## 3. Memory Management Strategy

- **Explicit Allocators:** Every struct that requires memory (`Solver`, `Expression`, etc.) takes an `Allocator` in its `init` function.
- **Ownership:** `Solver` owns the memory for the tableau and its internal structures. Users are responsible for `Variable` handles (which are trivial).
- **Cleanup:** Strict adherence to the `deinit` pattern.

## 4. Coding Style: "Linux-Kernel Zig"

- **Block Comments:** Every complex mathematical operation (like `pivot`) must have a block comment explaining the "Why" and the "How" in plain English.
- **Naming:** `snake_case` for functions and variables, `PascalCase` for types.
- **Errors:** Explicit error sets for solver failures (e.g., `UnsatisfiableConstraint`).

## 5. Directory Structure
```
src/
├── root.zig
├── variable.zig
├── expression.zig
├── constraint.zig
├── row.zig
├── solver.zig
└── tests.zig
```
