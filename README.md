# Casowary-Zig

A high-performance implementation of the Cassowary linear constraint solver in Zig, targeting WebAssembly (WASM) for high-efficiency layout engines.

## Features

- **Blazing Fast**: Written in Zig with a focus on cache locality and low-level optimization.
- **WASM Ready**: Designed to be embedded in web applications, games, or UI frameworks.
- **Constraint-Driven**: Handles complex layouts with equalities and inequalities ($<=$, $==$, $>=$, strengths).

## Project Structure

- `/src`: Core Zig implementation of the Simplex solver.
- `/web`: Svelte-based demonstration of the solver in a portfolio layout.
- `/openspec`: Architecture and progress documentation.
- `/research`: Background research and constraint logic notes.

## Getting Started

### Web Demo
```bash
cd web
npm install
npm run dev
```

### Building Zig (WASM)
```bash
zig build -Dtarget=wasm32-freestanding -Doptimize=ReleaseSmall
```

## Documentation
See `openspec/architecture.md` and `openspec/PROGRESS.mdx` for technical details and current roadmap.
