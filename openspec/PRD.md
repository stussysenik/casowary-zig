# PRD: Cassowary-Zig Layout Engine

## 1. Goal
Implement a high-performance, idiomatic Zig port of the Cassowary constraint solving algorithm. This library will serve as the foundation for modern UI layout engines in Zig, prioritizing memory transparency, cache locality, and ease of integration.

## 2. Core Features
- **Linear Constraint Solving:** Support for linear equality and inequality constraints.
- **Constraint Priorities:** Four standard strengths: `Required`, `Strong`, `Medium`, and `Weak`.
- **Incremental Solver:** Efficiently add and remove constraints without full re-computation.
- **Edit Variables:** Support high-frequency updates (e.g., UI dragging) via "suggested values."
- **Variable Tracking:** Efficiently retrieve changed variable values.

## 3. Non-Goals
- Non-linear constraint solving.
- Native UI component library (this is a logic-only library).
- Automatic multi-threading (solving is inherently sequential for a single system).

## 4. Success Criteria
- **Zero Hidden Allocations:** All memory usage must be via an explicitly passed `Allocator`.
- **API Ergonomics:** Clean, "Zig-native" API using the `init`/`deinit` pattern.
- **Performance:** Comparable to or faster than Kiwi (C++) by leveraging Zig's cache-friendly structures.
- **Human Readable:** Codebase must be documented with "Linux-kernel style" block comments explaining the mathematical intent of each operation.

## 5. Mathematical Foundation
- Based on the **Simplex Algorithm** (Dual Simplex).
- Uses **floating-point strengths** (as in Kiwi/cassowary-rs) instead of lexicographic vectors for performance.
- Tableau-based representation with basic and non-basic variables.
