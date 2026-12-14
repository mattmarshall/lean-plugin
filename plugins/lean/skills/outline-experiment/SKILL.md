---
name: outline-experiment
description: Preregister a computational experiment in Lean 4 - the procedure, the design, the hypothesis and the decision rule - so Python or TypeScript runners can execute it at full scale and be checked trial for trial against Lean first. Use for simulations, randomized algorithms, comparisons of strategies or parameters, benchmarks of behavior, and any "run it many times and compare" question.
argument-hint: "<question to test, or a description of the procedure>"
---

# Outline an experiment in Lean

Lean states the experiment once: the exact procedure, the design (arms, sizes,
trials, seed) and the rule that decides the outcome, all written before any
results exist. Faster runners in Python or TypeScript then run it at full
scale, but only after reproducing Lean exactly on small trials.

A worked example is in `${CLAUDE_SKILL_DIR}/examples/balls-into-bins/`: does
choosing the less loaded of two random bins lower the maximum load? Read it
before writing a new one.

## Steps

1. **Pin down the question** in one sentence, and the measurement that
   answers it (the maximum load after `n` balls; requests denied per hour).
   If several measurements are possible, choose one as primary before
   running anything.

2. **Write the procedure** in `Model.lean`, as for any outline
   (`outline-problem` skill): total, computable definitions.
   - Randomness comes only from `Conformance.SplitMix64` (copy it from the
     `translate` skill's `assets/lean/Conformance/`). Thread the generator
     through explicitly; the draw order is part of the procedure, so document
     it.
   - One trial is a function of its parameters and a seed:
     `trial (n m d : Nat) (seed : UInt64) : Array Nat`.
   - Derive per-trial seeds from one design seed (`trialSeeds seed k`), so the
     whole experiment is reproducible from the design.

3. **Preregister** in `Experiment.lean`. Its docstring has these sections:

   ```lean
   /-!
   # <Name>: preregistration

   ## Question
   ## Hypothesis        (H1, and what would count against it)
   ## Expectation       (what theory or prior work predicts, with sources)
   ## Measurement       (the primary statistic, per trial)
   ## Design            (arms, sizes, trials per cell, seed: mirrors `design`)
   ## Decision rule     (exact statistic and threshold, decided now)
   ## Guarantees        (what is proven or checked about the procedure)
   ## Not claimed       (what a positive result would still not show)
   -/
   ```

   Then the design as a value, which runners read and never restate:

   ```lean
   structure Design where
     sizes : List Nat
     choices : List Nat
     trials : Nat
     seed : UInt64

   def design : Design :=
     { sizes := [100, 1000, 10000], choices := [1, 2], trials := 100, seed := 20261214 }
   ```

   Prove the facts the runners rely on: shapes and sizes (`trial_size`),
   ranges (`sample_lt`), conservation (`#guard` that the loads sum to `m`
   across a grid). These make a broken port fail loudly rather than produce
   plausible numbers.

4. **Choose a decision rule you can compute simply**: for a difference of
   means, "the 95% normal-approximation confidence interval of
   mean(A) − mean(B) lies above zero at every size"; for paired outcomes, a
   sign test with a stated threshold. Say how many trials, and why that is
   enough (a pilot run of the Lean procedure on small sizes helps). Do not
   change the rule after seeing results; if you must, record the deviation
   and report both.

5. **Emit** the design (`Design.lean`: `main` prints it as JSON) and the
   conformance vectors (`Vectors.lean`: small trials, the sampler, the seed
   derivation). Commit both. Records that cross a language boundary should
   have a `.proto` schema; keep their JSON in proto3 JSON form.

6. **Translate and run** with the `translate` skill's experiment-runner
   steps: replay the vectors, read the design, run every cell, apply the rule,
   write results, and add a `--check` mode that fails when a rerun disagrees
   with the committed results. Running the same design in both Python and
   TypeScript and getting identical trial outcomes is a strong check on both.

7. **Report** with a table per cell, the decision for each size, the verdict
   on H1, any deviation from the preregistration, and the assurance ledger:
   which facts about the procedure are proven, which are checked, and that the
   runners are checked against Lean on the vectors (sampled), not proven.

## Pitfalls

- A runner that draws random numbers in a different order is a different
  experiment. The trial vectors catch this; keep a family of full small
  trials, not only the helpers.
- Statistics computed from floats differ in the last bit between languages
  and Python versions. Compare trial outcomes exactly and derived floats
  within a stated tolerance.
- A design written in two places drifts. Runners read `design.json`; nothing
  in them names a size or a seed.
