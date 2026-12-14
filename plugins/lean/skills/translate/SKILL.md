---
name: translate
description: Translate a Lean 4 outline or experiment into runnable Python or TypeScript that is checked against Lean. Lean emits conformance vectors that the port must reproduce exactly; rules_lang (aion_emit) generates shared contracts such as names, constants and record types; Bazel or plain scripts run the checks. Use when turning a Lean model into code, porting Lean definitions, generating types or constants from Lean, writing an experiment runner, or when a port disagrees with Lean.
argument-hint: "<Lean module or definitions> [python|typescript|both]"
---

# Translate Lean into Python and TypeScript

A port is only as good as its check. The Lean definitions are the reference;
the port must reproduce them on every vector Lean prints, and anything shared
by name (fields, constants, decision strings) should be generated from Lean
rather than retyped.

## Choose a strategy

| What crosses into the other language | Use | What you can then claim |
|---|---|---|
| Behavior: functions, procedures, algorithms | **A.** Hand translation, checked by Lean conformance vectors | The port agrees with Lean on every vector. The theorems hold for the port only as far as the vectors reach. |
| A contract: names, constants, record shapes, docs | **B.** rules_lang `aion_emit` from a Lean `Lir.Module` | The contract is Lean's; a drift test fails when a committed copy is stale. |
| A whole file: a table, fixtures, a design record | **C.** A Lean `main` that prints it (`lean_emit`, `lean_regen_test`, `lake exe`) | The file is Lean's output. |
| Exactness matters more than speed or deployment | **D.** Call a Lean binary (`lean_binary` or `lake build`) over JSON on stdin and stdout | It is Lean. |

Most projects combine A for behavior, B for the contract and C for designs and
fixtures. There is no Lean-to-Python or Lean-to-TypeScript compiler for
general code: rules_lang's `Lir` has no arithmetic, loops or arrays, so it
cannot carry an algorithm. Do not try to force one through `raw` strings.

## A. Checked translation

1. **Copy the assets** from `${CLAUDE_SKILL_DIR}/assets/` into the project,
   unchanged: `lean/Conformance.lean` and `lean/Conformance/*.lean` into the
   Lean tree; `python/*.py` next to the Python port; `typescript/*.ts` next to
   the TypeScript port; `mutation/mutation_test.py` wherever the project
   keeps tools. Read `assets/proto/vector.proto` for the file format. If an
   asset needs a fix, fix it in every copy.
2. **Write `Vectors.lean`**: a `main : IO Unit` that prints one vector per
   line with `Conformance.family` and `Conformance.emit`. Put
   `deriving instance ToJson for …` here, not in the model. Cover each public
   function with its own family: zero and empty inputs, boundaries, the
   cases the theorems are about, values that make Lean semantics differ from
   the target language (see the table below), and a few hundred deterministic
   pseudo-random cases drawn with `Conformance.SplitMix64`. Hundreds to a few
   thousand vectors is typical. See `references/vectors.md`.
3. **Emit the file.** Lake: add `lean_exe vectors where root := \`Pkg.Vectors`
   and run `lake exe vectors > vectors/pkg.jsonl`. Bazel: `lean_regen_test`
   (`references/bazel.md`). Commit the file so the ports run without Lean.
4. **Translate each definition**, naming the Lean definition in its
   docstring. Keep the structure: same argument order, same draw order for
   randomness, same tie-breaking. Map types with the table below; use the
   `lean_compat` helpers wherever Lean's arithmetic differs.
5. **Write the adapters and the test.** One adapter per `fn` turns JSON
   arguments into the port's types, calls it and turns the result back into
   Lean's JSON shape. Python: `check_vectors(path, ADAPTERS)` in a `unittest`.
   TypeScript: `checkVectors(path, adapters)` in a `node:test`. Assert that
   every family was checked at least once, so a dropped family cannot pass
   quietly. Read the vector path from `CONFORMANCE_VECTORS` with the committed
   file as the default.
6. **Prove the check can fail.** List three or more bugs the vectors should
   catch in a `mutations.json` next to the port: a `Nat` subtraction that no
   longer truncates, a flipped tie-break, draws in the wrong order, an index
   that wraps instead of defaulting (schema: `assets/proto/mutation.proto`).
   Then run `assets/mutation/mutation_test.py`, which applies each bug to a
   scratch copy and requires the conformance test to report mismatches:

   ```sh
   CONFORMANCE_VECTORS=../vectors/pkg.jsonl python3 mutation_test.py \
     --mutations mutations.json --port-dir . --abs-env CONFORMANCE_VECTORS \
     -- '{python}' test_conformance.py        # or: -- node --test conformance.test.ts
   ```

   A surviving mutation means the vectors are too weak: add cases until it is
   caught, never delete the mutation. Keep the list and run it in CI
   (`references/bazel.md`).
7. **Report** the literal test output (counts per function, pass or fail),
   the mutation result, and which theorems the vectors exercise. Do not
   describe a port as verified or proven; it is checked against Lean on the
   listed vectors.

Language specifics: `references/python.md`, `references/typescript.md`.

## Type mapping

| Lean | Python 3.9+ | TypeScript (Node 22.18+) |
|---|---|---|
| `Nat` | `int`, checked `>= 0` (`require_nat`) | `bigint` (`requireNat`) |
| `Int` | `int` | `bigint` |
| `UInt64`, `UInt32`, `UInt8` | `int`, wrapped with `u64`/`uint` after every operation | `bigint` with `BigInt.asUintN` |
| `Float` | `float`, encoded by bits (`f64_from_bits`) | `number`, encoded by bits (`f64FromBits`) |
| `Bool` | `bool` | `boolean` |
| `String` | `str` (length counts code points, like Lean) | `string`; use `strLength` and `strCompare`, not `.length` and `<` |
| `Option α` | `Optional[α]`, `None` for `none` | `α \| null` |
| `List α`, `Array α` | `list` | `ReadonlyArray<α>` or `α[]` |
| `α × β` | `tuple` (JSON `[a, b]`) | `[A, B]` |
| `structure` | `@dataclass(frozen=True)` with Lean's field names | `interface` with `readonly` fields |
| `inductive` with nullary constructors | string constants (JSON `"ctor"`) | string literal union |
| `inductive` with data | tagged values (JSON `{"ctor": {...}}`) | discriminated union |

All Lean integers are `bigint` in TypeScript at the boundary. Narrowing to
`number` inside a port is allowed only where the value is provably small
(an array index, a count bounded by an input size); say so in a comment and
check it at the boundary, as the `outline-experiment` skill's
`examples/balls-into-bins/typescript/adapters.ts` does.

## Where Lean's semantics differ

Each of these has broken a real port. `references/type-mapping.md` has the
verified values.

- `Nat` subtraction truncates: `3 - 5 = 0`. Use `nat_sub` / `natSub`.
- `Int` division is Euclidean: `-7 / 2 = -4`, `7 / -2 = -3`, and `%` is never
  negative. Python's `//` floors and JavaScript's `/` truncates. Use
  `int_ediv`/`int_emod` (`intEdiv`/`intEmod`).
- Division by zero is `0`, and `x % 0 = x`. Python raises; JavaScript's
  `bigint` throws a `RangeError`.
- Fixed-width integers wrap silently.
- `Float.toString` and `toJson` on floats round to a few digits. Never compare
  floats through text; encode bits with `Conformance.f64`.
- `Float.round` rounds half away from zero; Python's `round` rounds half to
  even. `Float.toUInt64` saturates (negative to `0`).
- `String.length` counts Unicode scalar values; JavaScript's `.length`
  counts UTF-16 units. String `<` compares code points.
- `Array.modify`, `Array.set!` and `getD` ignore or default an index out of
  range instead of raising.
- `List.mergeSort` is stable; so are Python's `sorted` and JavaScript's
  `Array.prototype.sort`. Hash map iteration order is not shared: sort.

## B. Contracts with rules_lang

Use `aion_emit` when two ports must agree on names and shapes, and you want
Lean to be the only place they are written. State the contract as a
`Polyglot.Core.Lir.Module` in Lean, emit TypeScript with rules_lang's built-in
toolchain, and emit Python with the plugin's renderer,
`assets/lean/LirPython.lean`, through a custom `aion_emit_toolchain`. Derive
values from Lean (for example the strings Lean's `ToJson` writes) instead of
typing them twice. Setup, the supported subset and the known limits are in
`references/rules-lang.md`.

## C. Lean prints the file

For a design record, a lookup table or fixtures, write a `main` that prints
the file, commit its output, and keep it current with `lean_regen_test`
(Bazel) or a CI step that regenerates it and runs `git diff --exit-code`.
Runners read the file; they never restate what it says.

## D. Call Lean directly

Build the Lean `main` as a binary that reads JSON requests on stdin and writes
JSON results on stdout, and call it with `subprocess.run` or
`child_process.spawnSync`. It needs the Lean runtime where the program runs and
costs a process start per call (batch requests). Use it for small volumes
where a second implementation is not worth maintaining.

## Data that crosses a boundary

The vector file's envelope is the `lean.conformance.v1.Vector` message in
`assets/proto/vector.proto`; each line is its proto3 JSON form. Define other
records that cross a process, language or file boundary (designs, results,
requests) as `.proto` messages too, unless the project already standardizes on
another schema language. Keep their JSON in proto3 JSON form so a protobuf
reader can load it, and note anywhere exactness depends on reading integers
with an exact JSON parser.

## Experiments

An experiment runner (see the `outline-experiment` skill) is a port plus a
driver:

1. Replay the vectors first and stop on any disagreement.
2. Read the design Lean printed; never restate sizes, arms, trial counts or
   seeds in the runner.
3. Derive per-trial seeds the way the Lean design says (`trialSeeds`).
4. Apply the preregistered decision rule exactly as written in Lean.
5. Write a results file, and add a `--check` mode that fails when a rerun
   disagrees with the committed results. Compare integer outcomes, means of
   integers and verdicts exactly; compare derived floats (standard
   deviations, interval ends) with a stated tolerance such as `1e-9`, because
   Python versions and languages round the last bit differently.

The `outline-experiment` skill's `examples/balls-into-bins/` folder does all
of this in both languages.
