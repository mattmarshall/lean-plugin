import BallsIntoBins.Experiment
import Lean.Data.Json

/-!
Prints the preregistered `BallsIntoBins.design` as JSON. `run_experiment.py`
reads this file, so the design is stated once, in Lean.
-/

open Lean BallsIntoBins in
def main : IO Unit :=
  IO.println (Json.mkObj [
    ("sizes", toJson design.sizes),
    ("choices", toJson design.choices),
    ("trials", toJson design.trials),
    ("seed", toJson design.seed.toNat)
  ]).compress
