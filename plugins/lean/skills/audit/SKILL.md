---
name: audit
description: Audit how much a Lean 4 codebase, or a project that claims Lean-backed guarantees, actually proves - proof escapes (sorry, admit, native_decide, axioms, unsafe), build gates that cannot fail, stale or untested generated code, and ports that are not checked against Lean. Use before trusting, publishing or reviewing "proven" or "verified" claims, including when someone pastes the Lean or CI configuration behind such a claim and asks whether it holds, or when taking over a Lean repository.
argument-hint: "[repository or package path]"
---

# Audit Lean-backed claims

The question is not "does it build" but "what would have to be wrong for a
claim to be false and every check still pass". Work through each section,
record findings as you go, and report them in one table at the end.

## 1. Proof escapes

```sh
python3 "${CLAUDE_PLUGIN_ROOT}/hooks/proof_guard.py" $(git ls-files '*.lean')
```

lists every `sorry`, `admit`, `native_decide` or `decide +native`, `axiom`,
`unsafe`, `@[implemented_by]` and `@[extern]` outside comments and strings.
For each, find which advertised theorems depend on it: run
`#print axioms <theorem>` for the headline theorems in a scratch file, or read
an existing `lean_axiom_test`. Anything beyond `propext`, `Classical.choice`
and `Quot.sound` means the theorem is not proven as stated.

## 2. Gates that cannot fail

A gate that cannot fail proves nothing. Check each one by making it fail on
purpose in a scratch copy or a throwaway branch, then restore it.

| Gate | What to look for |
|---|---|
| `sorry` fails the build | rules_lean below 0.7.0 passes a `sorry` green. Check `MODULE.bazel`. `forbid_sorry = False` on a target that holds published theorems. Lake: no `warningAsError`, and no CI step that fails on the "declaration uses 'sorry'" warning. |
| Axiom audit | No `lean_axiom_test` (or `#print axioms` check in CI) for the headline theorems; an `allowed_axioms` list wider than the default; theorem lists that miss the theorems the README advertises. |
| Generated-file drift | Committed generated files (vectors, designs, contracts, emitted sources) with no `lean_regen_test`, `diff_test` or regenerate-and-`git diff --exit-code` step. |
| Retired or stubbed rules | Macros that keep old test names but do nothing (a `*_retired.bzl` or `noop` shim, a test that only runs `true`, tests tagged `manual` and never run). List them by name. |
| CI | The checks exist but CI does not run them (wrong target pattern, `--build_tests_only` missing tests, skipped platforms). |

## 3. Ports and generated code

- Each port (Python, TypeScript, Rust, …) of Lean definitions has a test that
  replays Lean-emitted vectors, every vector family is checked at least once,
  and the test reads Lean's fresh output in CI rather than only a committed
  copy.
- Break the port in one place (a truncating subtraction, a tie-break) and run
  its test. It must fail. Record how many vectors caught it.
- Generated contracts (rules_lang `gnomon_emit`) have drift tests, and the code
  that uses them is exercised by a test.
- Floats cross the boundary by bits, not text; integers above 2^53 are not
  passed through JavaScript `number`.

## 4. Toolchain consistency

- One Lean version everywhere: `lean-toolchain`, Bazel's registered toolchain,
  Mathlib's tag, and any prebuilt `.olean` archive or atlas (rules_lang's
  atlas is `v4.30.0-rc2`). Mixed versions fail to load or, worse, test a
  different build than they ship.
- Platforms: prebuilt Lean artifacts that do not exist for a CI platform
  (rules_lang's atlas has no Linux arm64).

## 5. Claims versus ledger

Read the README, docs and docstrings for words like proven, verified,
guaranteed, correct. Each needs a theorem that is proven by the checks above,
and the theorem must say what the prose says (check hypotheses: a bound proven
only for valid states does not cover invalid input).

## Report

| Severity | Finding | Evidence | Fix |
|---|---|---|---|
| high | a claim is false or unproven while presented as proven | file:line, command output | … |
| medium | a gate cannot fail, or a port is unchecked | … | … |
| low | drift risk, missing docs, version skew without current failure | … | … |

Paste the literal output of every command you ran. Say what you did not
check.
