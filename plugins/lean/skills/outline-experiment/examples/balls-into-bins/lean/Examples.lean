import BallsIntoBins.Model

/-!
# Balls into bins: checked examples

The conservation property (loads sum to the number of balls) is checked here on
a grid of small cases rather than proved; `Experiment.lean` says so. Each
`#guard` runs when the module compiles.
-/

namespace BallsIntoBins

/-- Every ball lands somewhere when there is at least one bin. -/
def conserves (n m d : Nat) (seed : UInt64) : Bool :=
  (trial n m d seed).foldl (· + ·) 0 == m

#guard [1, 2, 7].all fun n => [0, 1, 13, 40].all fun m =>
  [1, 2, 3].all fun d => [0, 1, 99].all fun seed => conserves n m d seed

-- With no choices every ball goes to bin 0; with no bins the balls are dropped.
#guard trial 3 5 0 7 == #[5, 0, 0]
#guard trial 0 5 2 7 == #[]

-- Ties go to the bin drawn first.
#guard leastLoaded #[1, 0, 0] [2, 1] == 2

-- More choices never raise the max load on this seed (an observation, not a claim).
#guard maxLoad (trial 50 50 2 1) ≤ maxLoad (trial 50 50 1 1)

end BallsIntoBins
