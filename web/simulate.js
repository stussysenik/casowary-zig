// Mocking the Cassowary-Zig API for the demo simulation
class MockSolver {
  constructor() {
    this.vars = { x: 0, width: 100, container: 500 };
  }

  suggestValue(name, val) {
    console.log(`[Solver] Suggesting ${name} = ${val}`);
    if (name === 'x') {
      // Logic mirrors the Zig Simplex result for: 0 <= x <= (container - width)
      this.vars.x = Math.max(0, Math.min(val, this.vars.container - this.vars.width));
    }
  }

  getValue(name) {
    return this.vars[name];
  }
}

async function runDemo() {
  const solver = new MockSolver();
  
  console.log("--- Initial State ---");
  console.log(`Box X: ${solver.getValue('x')}`);

  const dragPoints = [50, 250, 450, 600, -100];

  dragPoints.forEach(point => {
    console.log(`\nUser Drags to: ${point}`);
    solver.suggestValue('x', point);
    console.log(`Resulting Box X: ${solver.getValue('x')} (Constrained!)`);
  });

  console.log("\n--- Demo Complete ---");
}

runDemo();
