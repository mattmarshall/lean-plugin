import Conformance.SplitMix64

/-!
# Balls into bins: the procedure

Throw `m` balls into `n` bins. For each ball, sample `d` bins uniformly at
random (with replacement) and put the ball in the least loaded of them; ties go
to the bin sampled first. The measurement is the maximum load.

Randomness comes only from `Conformance.SplitMix64`, so a Python or TypeScript
port that draws in the same order reproduces every trial bit for bit. The draw
order is part of the procedure: the `d` choices for a ball are drawn first to
last, then the next ball's.
-/

namespace BallsIntoBins
open Conformance

/-- Draw `k` bin indices in `[0, n)`, first draw first. -/
def sample (n : Nat) : Nat → SplitMix64 → List Nat × SplitMix64
  | 0, g => ([], g)
  | k + 1, g =>
    let (c, g) := g.below n
    let (cs, g) := sample n k g
    (c :: cs, g)

/-- The least loaded of `choices`; the earliest wins ties. `0` when there are none. -/
def leastLoaded (loads : Array Nat) (choices : List Nat) : Nat :=
  match choices with
  | [] => 0
  | c :: cs => cs.foldl (fun best i => if loads.getD i 0 < loads.getD best 0 then i else best) c

/-- Throw one ball with `d` choices among `n` bins. -/
def throwBall (n d : Nat) (loads : Array Nat) (g : SplitMix64) : Array Nat × SplitMix64 :=
  let (choices, g) := sample n d g
  (loads.modify (leastLoaded loads choices) (· + 1), g)

/-- Throw `k` more balls, threading the loads and the generator. -/
def throwMany (n d : Nat) : Nat → Array Nat → SplitMix64 → Array Nat
  | 0, loads, _ => loads
  | k + 1, loads, g =>
    let (loads', g') := throwBall n d loads g
    throwMany n d k loads' g'

/-- Throw `m` balls into `n` empty bins with `d` choices each; the final loads. -/
def trial (n m d : Nat) (seed : UInt64) : Array Nat :=
  throwMany n d m (Array.replicate n 0) ⟨seed⟩

/-- The measurement: the fullest bin's load. -/
def maxLoad (loads : Array Nat) : Nat := loads.foldl max 0

/-- Seeds for `k` independent trials, derived from one design seed. -/
def trialSeeds (seed : UInt64) (k : Nat) : List UInt64 := (SplitMix64.mk seed).take k

end BallsIntoBins
