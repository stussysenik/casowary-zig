# Implementation Plan: Phase 1 (Core Foundations) - COMPLETED

This phase focuses on the fundamental data structures and the basic solver loop.

## 1. Setup & Scaffolding
- [x] Create directory structure.
- [x] Define `Variable` and `Symbol` in `src/variable.zig`.
- [x] Implement `Expression` arithmetic in `src/expression.zig`.

## 2. Constraints & Strengths
- [x] Define `Strength` levels and constant scaling.
- [x] Implement `Constraint` structure (Expression + Operator).
- [x] Implement `Constraint` factory methods.

## 3. The Tableau Row
- [x] Implement `Row` struct in `src/row.zig`.
- [x] Add methods for row substitution and basic arithmetic.

## 4. The Solver (MVP)
- [x] Implement `Solver` initialization.
- [x] Implement `add_constraint`.
- [x] Implement the `pivot` operation with full block comments.
- [x] Implement `dual_optimize` and `optimize`.

## 5. Verification
- [x] Unit tests for `Expression` arithmetic (covered in integration tests).
- [x] Simple solver test: 2 variables, 1 equality constraint.
- [x] Simple inequality test.

## 6. Advanced Features (Phase 2) - COMPLETED
- [x] Edit Variables (`add_edit_variable`, `suggest_value`).
- [x] Variable removal (`remove_constraint`).
- [ ] Performance optimizations (MultiArrayList) - Deferred until benchmarking.
