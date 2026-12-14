import BallsIntoBins.Model

/-!
# Balls into bins: preregistered experiment

Written before any trial was run. Results live in `../results/`, never here;
editing this design after seeing them turns the run into an exploratory one,
and the report must say so.

## Question

Does letting each ball pick the less loaded of two random bins ("power of two
choices") reduce the maximum load compared with one random bin?

## Hypothesis

**H1.** For every `n` in the design, with `m = n` balls, the mean maximum load
over the trials is lower with `d = 2` than with `d = 1`.

Theory predicts growth like `ln n / ln ln n` for `d = 1` and
`ln ln n / ln 2 + O(1)` for `d = 2`, so the gap should widen with `n`.

## Decision rule

H1 holds for a given `n` when the 95% normal-approximation confidence interval
of `mean(d=1) - mean(d=2)` lies entirely above zero. H1 is supported only if it
holds for every `n`. A gap that does not widen with `n` is reported as a
deviation from the theoretical prediction, not as a failure of H1.

## What Lean guarantees, and what it does not

- Proved: a throw keeps the number of bins (`throwBall_size`), every sampled
  index is in range (`sample_lt`), and `trial` returns `n` loads (`trial_size`).
- Checked on small cases (`#guard` in `Examples.lean`): the loads always sum
  to `m`.
- Not claimed: anything statistical. The Lean model fixes what one trial *is*;
  the analysis in `python/run_experiment.py` measures it.
-/

namespace BallsIntoBins
open Conformance

/-- The preregistered design. The Python runner reads this value from the Lean
vectors rather than restating it, so the two cannot drift apart. -/
structure Design where
  sizes : List Nat
  choices : List Nat
  trials : Nat
  seed : UInt64
  deriving Repr, DecidableEq

def design : Design :=
  { sizes := [100, 1000, 10000], choices := [1, 2], trials := 100, seed := 20261214 }

theorem sample_lt (n k : Nat) (g : SplitMix64) (hn : 0 < n) :
    ∀ c ∈ (sample n k g).1, c < n := by
  induction k generalizing g with
  | zero => simp [sample]
  | succ k ih =>
    intro c hc
    simp only [sample, List.mem_cons] at hc
    rcases hc with rfl | hc
    · simp only [SplitMix64.below, Nat.ne_of_gt hn, if_false]
      exact Nat.mod_lt _ hn
    · exact ih _ c hc

theorem throwBall_size (n d : Nat) (loads : Array Nat) (g : SplitMix64) :
    (throwBall n d loads g).1.size = loads.size := by
  simp [throwBall]

theorem throwMany_size (n d k : Nat) (loads : Array Nat) (g : SplitMix64) :
    (throwMany n d k loads g).size = loads.size := by
  induction k generalizing loads g with
  | zero => rfl
  | succ k ih => simp only [throwMany]; rw [ih, throwBall_size]

theorem trial_size (n m d : Nat) (seed : UInt64) : (trial n m d seed).size = n := by
  simp [trial, throwMany_size]

end BallsIntoBins
