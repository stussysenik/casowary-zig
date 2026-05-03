export class CassowarySolver {
  constructor(wasmInstance) {
    this.wasm = wasmInstance.exports;
    this.ptr = this.wasm.solver_create();
    this.varCount = 0;
  }

  destroy() {
    this.wasm.solver_destroy(this.ptr);
  }

  createVariable() {
    return this.varCount++;
  }

  addConstraint(expression, operator, strength, id) {
    const exprPtr = this.wasm.expression_create();
    for (const [varId, coeff] of Object.entries(expression.terms)) {
      this.wasm.expression_add_term(exprPtr, BigInt(varId), coeff);
    }
    this.wasm.expression_set_constant(exprPtr, expression.constant || 0);

    const opMap = { '<=': 0, '==': 1, '>=': 2 };
    const res = this.wasm.solver_add_constraint(
      this.ptr,
      exprPtr,
      opMap[operator],
      strength,
      BigInt(id)
    );
    return res === 0;
  }

  addEditVariable(varId, strength) {
    return this.wasm.solver_add_edit_variable(this.ptr, BigInt(varId), strength) === 0;
  }

  suggestValue(varId, value) {
    return this.wasm.solver_suggest_value(this.ptr, BigInt(varId), value) === 0;
  }

  getValue(varId) {
    return this.wasm.solver_get_value(this.ptr, BigInt(varId));
  }
}

export async function initSolver(wasmUrl) {
  const response = await fetch(wasmUrl);
  const buffer = await response.arrayBuffer();
  const module = await WebAssembly.instantiate(buffer, {
    env: {
      // Add any necessary imports for the Zig WASM
      // e.g. memory if not exported, or print functions
    }
  });
  return new CassowarySolver(module.instance);
}
