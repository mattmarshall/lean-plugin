import BallsIntoBins.Experiment
import Conformance.Vector

/-!
# Balls into bins: conformance vectors

Small trials, single throws, the choice rule and raw generator output. A port that reproduces
these bit for bit runs the same procedure; only then may it run the full design
at sizes Lean is not asked to compute. The preregistered design is data, not
behavior, so `Design.lean` prints it to its own file.
-/

namespace BallsIntoBins.Vectors
open Lean Conformance

def u64 (x : UInt64) : Json := toJson x.toNat
def nats (xs : Array Nat) : Json := toJson xs

def generatorCases : List (List Json × Json) :=
  ([0, 1, 20261214, 0xFFFFFFFFFFFFFFFF] : List UInt64).map fun seed =>
    ([u64 seed, toJson (5 : Nat)], toJson ((SplitMix64.mk seed).take 5 |>.map (·.toNat)))

def throwCases : List (List Json × Json) := Id.run do
  let mut out := []
  for loads in ([#[0, 0, 0], #[2, 0, 1], #[5]] : List (Array Nat)) do
    for d in [0, 1, 2, 3] do
      for seed in ([3, 4] : List UInt64) do
        let n := loads.size
        let (l, g) := throwBall n d loads ⟨seed⟩
        out := out ++ [([toJson n, toJson d, nats loads, u64 seed], toJson [nats l, u64 g.state])]
  return out

/-- The choice rule on its own, including choices beyond the loads array, where
`Array.getD` reads `0`: a port must not wrap or reject those indices. -/
def leastLoadedCases : List (List Json × Json) := Id.run do
  let mut out := []
  for loads in ([#[], #[0], #[3, 1], #[2, 0, 1]] : List (Array Nat)) do
    for choices in [[], [0], [5], [1, 7], [7, 1], [0, 2, 1], [9, 0], [2, 2]] do
      out := out ++ [([nats loads, toJson choices], toJson (leastLoaded loads choices))]
  return out

/-- Throws with more bins than the loads array holds: a draw past the end
reads load `0` and `Array.modify` leaves the array unchanged. -/
def wideThrowCases : List (List Json × Json) := Id.run do
  let mut out := []
  for loads in ([#[], #[5], #[1, 1]] : List (Array Nat)) do
    for d in [1, 2] do
      for seed in ([3, 4, 5] : List UInt64) do
        let n := loads.size + 4
        let (l, g) := throwBall n d loads ⟨seed⟩
        out := out ++ [([toJson n, toJson d, nats loads, u64 seed], toJson [nats l, u64 g.state])]
  return out

def trialCases : List (List Json × Json) := Id.run do
  let mut out := []
  for n in [1, 2, 5, 10] do
    for m in [0, 1, 10, 50] do
      for d in [0, 1, 2, 3] do
        for seed in ([1, 2, 0xDEADBEEF] : List UInt64) do
          out := out ++ [([toJson n, toJson m, toJson d, u64 seed], nats (trial n m d seed))]
  return out

def seedCases : List (List Json × Json) :=
  [([u64 design.seed, toJson design.trials],
    toJson ((trialSeeds design.seed design.trials).map (·.toNat)))]

end BallsIntoBins.Vectors

open BallsIntoBins BallsIntoBins.Vectors Conformance in
def main : IO Unit :=
  emit (family "take" generatorCases ++ family "throwBall" (throwCases ++ wideThrowCases)
    ++ family "trial" trialCases ++ family "trialSeeds" seedCases
    ++ family "leastLoaded" leastLoadedCases)
