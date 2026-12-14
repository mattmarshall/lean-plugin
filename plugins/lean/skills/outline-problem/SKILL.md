---
name: outline-problem
description: Turn a problem, algorithm, protocol or business rule into a Lean 4 outline - a problem card, an executable model, the required properties stated as theorems, worked examples, and an assurance ledger saying what is proven and what is not. Use when someone wants to outline, specify, model or formalize a problem in Lean, or to pin down exactly what a program must do before writing it in Python or TypeScript.
argument-hint: "<problem description, file, or issue>"
---

# Outline a problem in Lean

The outline is the reference everything else is checked against. It has to
run (so Lean can compute expected answers), be precise about edge cases (so
ports cannot quietly differ), and say honestly how much of it is proven.

A worked example is in `${CLAUDE_SKILL_DIR}/examples/token-bucket/`: a rate
limiter with its model, four proven properties and examples. Read it before
writing a new outline.

## Steps

1. **Find the project.** If there is no Lean project yet, set one up with the
   `lean-project` skill first. Use one namespace per problem
   (`TokenBucket`), with modules `Model`, `Spec` and `Examples`, and a root
   module that imports them.

2. **Write the problem card** as the module docstring of `Model.lean`:

   ```lean
   /-!
   # <Name>: reference model

   ## Problem card

   <Two to four sentences: what is decided or computed, from what.>

   - Inputs: <each input, with units and ranges>.
   - Output: <what comes back>.
   - <Edge case>: <what happens; e.g. clock skew, empty input, ties>.
   - Out of scope: <what this model deliberately ignores>.
   -/
   ```

   Fill gaps with explicit assumptions written into the card. Ask the user only
   about choices that change the answer (a tie-break, a rounding rule, what
   happens at zero), at most three questions, and record the answers in the
   card.

3. **Write the model** in `Model.lean`: data as `structure`s and
   `inductive`s, behavior as total, computable `def`s.
   - `Nat` for counts and sizes, `Int` when values can be negative, `Rat` or
     scaled integers for exact fractions. Use `Float` only when the problem is
     about floating point: almost nothing about `Float` can be proven.
   - Add `deriving Repr, DecidableEq` so examples can compare values.
   - Recursion must be structural or have a `termination_by`. No `partial`,
     no `IO`, no `unsafe`: those cannot be reasoned about.
   - Every choice the card makes (truncating subtraction, which item wins a
     tie, the order of random draws) must be visible in the code, with a
     docstring when a port could get it wrong.
   - Keep JSON and other serialization out of the model.

4. **State the properties** in `Spec.lean` as theorems, each with a docstring
   in plain words. Good outlines usually have three to eight:

   | Kind | Example |
   |---|---|
   | Invariant | the bucket never holds more than `capacity` |
   | Monotonicity | the clock never moves backwards |
   | Characterization | a request is allowed exactly when it fits after refill |
   | Bound | allowed cost ≤ capacity + refill × elapsed time |
   | Conservation | the loads sum to the number of balls thrown |
   | Equivalence | the fast version equals a simple reference version |
   | Round trip | `decode (encode x) = x` |

   Before stating a theorem, test it on small inputs with `#eval` or
   `#guard`; a false theorem wastes a proof attempt. Write `sorry` for
   proofs you have not done yet, so the outline compiles while it is being
   drafted; the `prove` skill finishes them.

5. **Write the examples** in `Examples.lean`: `#guard` for computed results
   and `example : … := by decide` for small facts. Include the case that
   motivated the problem, zero or empty inputs, each boundary, and each edge
   case named in the card. These are the first rows a translator reproduces.

6. **Keep the assurance ledger** as a table in the `Spec.lean` docstring, one
   row per claim:

   | Level | Meaning |
   |---|---|
   | proven | a theorem with no `sorry`, audited with `#print axioms` or `lean_axiom_test` |
   | checked | decided by the kernel on the listed finite cases (`decide`, `#guard`) |
   | sampled | a port reproduces Lean on the conformance vectors |
   | stated | written down, not yet proven (`sorry`) or not formalized |

   Never describe a claim at a higher level than its row says. The plugin's
   hook flags `sorry`, `native_decide` and new axioms as you write.

7. **Build** with `lake build` or `bazel build //<pkg>:all` and paste the
   literal output. A clean build with `sorry` still reports warnings; say how
   many theorems are still stated.

## Next

- `/lean:prove` to finish the stated theorems.
- `/lean:translate` to port the model to Python or TypeScript, checked
  against Lean.
- `/lean:outline-experiment` when the question is empirical ("which strategy
  does better?") rather than a property to prove.
