# lean

A Claude Code plugin for Lean 4. Outline a problem or an experiment in Lean,
prove what matters, then translate it into Python or TypeScript programs that
are checked against Lean on every vector Lean prints.

## Install

```
/plugin marketplace add mattmarshall/lean-plugin
/plugin install lean@lean-plugin
```

You need [elan](https://github.com/leanprover/elan) (for `lake` and `lean`)
and Python 3.9 or later. Node 22.18 or later runs the TypeScript ports.
Bazel is optional; the skills cover both Bazel (rules_lean, rules_lang) and
Lake.

### Updating

Auto-update is off by default for marketplaces added from GitHub. Turn it on
for `lean-plugin` under `/plugin` → Marketplaces, or update by hand. Refresh
the marketplace first (`claude plugin update` alone does not), then the
plugin, and restart Claude Code:

```
claude plugin marketplace update lean-plugin
claude plugin update lean@lean-plugin
```

To stay on one release, add the marketplace at its tag:
`/plugin marketplace add mattmarshall/lean-plugin#v<version>`. Each release
and its notes are on the
[releases page](https://github.com/mattmarshall/lean-plugin/releases).

## What it adds

| Piece | What it does |
|---|---|
| `/lean:outline-problem` | Turns a problem, algorithm or rule into a Lean outline: problem card, executable model, theorems, worked examples and an assurance ledger. |
| `/lean:outline-experiment` | Preregisters an experiment in Lean: the procedure, design, hypothesis and decision rule, with deterministic randomness. |
| `/lean:translate` | Ports a Lean model to Python or TypeScript and checks it against Lean-emitted conformance vectors; generates shared contracts with rules_lang. |
| `/lean:prove` | Proves the stated theorems without `sorry`, `native_decide` or new axioms, and audits what each proof rests on. |
| `/lean:audit` | Checks how much a Lean codebase actually proves: escapes, gates that cannot fail, stale generated files, unchecked ports. |
| `/lean:lean-project` | Sets up or repairs a Bazel (rules_lean) or Lake project. |
| `lean-prover` agent | Proves one theorem at a time with the compiler in the loop; the `prove` skill delegates hard theorems to it. |
| Proof guard hook | After each edit to a `.lean` file, flags `sorry`, `admit`, `native_decide`, `axiom`, `unsafe`, `@[implemented_by]` and `@[extern]`. It never blocks. Also runs as a CLI: `python3 hooks/proof_guard.py <files>`. |
| Lean language server | Starts `lake serve` for `.lean` files, so Claude sees diagnostics and goals. Needs a `lakefile.lean` and a `lean-toolchain` at the project root; the `lean-project` skill has a lakefile for Bazel-only projects. |

## How the pieces fit

1. **Outline** the problem in Lean: data, total and computable definitions,
   the properties as theorems, and small examples.
2. **Prove** the theorems, or record honestly which are only stated.
3. **Emit** conformance vectors from Lean: JSON Lines of inputs and Lean's
   outputs, covering edge cases and seeded random cases.
4. **Translate** by hand into Python or TypeScript, using helpers that
   reproduce Lean's arithmetic (`Nat` subtraction truncates, `Int` division is
   Euclidean, division by zero is zero). The port must reproduce every vector.
   Shared names and record types come from Lean through rules_lang.
5. **Run** the port at full scale: the experiment runner replays the vectors,
   reads the design Lean printed, applies the preregistered decision rule and
   can recheck committed results.

The claims stay graded: a theorem is *proven*, a finite fact is *checked*, a
port is *sampled* against Lean's vectors, and anything else is *stated*.

## Bundled files

- `skills/translate/assets/`: the Lean `Conformance` library (vector output,
  SplitMix64), the Python and TypeScript harnesses and Lean-compatibility
  helpers, and the vector format as a `.proto`.
- `skills/outline-problem/examples/token-bucket/`: a rate limiter outline with
  four proven properties and a rules_lang contract.
- `skills/outline-experiment/examples/balls-into-bins/`: a preregistered
  experiment with Python and TypeScript runners.
- `skills/lean-project/assets/`: Bazel and Lake project templates.

The repository that publishes this plugin builds and tests every example with
Bazel, including mutation checks on the ports.
