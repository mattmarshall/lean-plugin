import TokenBucket.Model
import Conformance.Vector
import Conformance.SplitMix64

/-!
# Token bucket rate limiter: conformance vectors

`main` runs the reference model over a bounded input space and prints one JSON
Lines vector per call. The Python and TypeScript translations replay every line
and must reproduce `expected` exactly.

The space is chosen to hit the edges a translation gets wrong:

- states above capacity (the model is total, so it must handle them),
- `now` earlier than `lastTick` (natural-number subtraction truncates to 0),
- zero capacity, zero refill and zero cost,
- seeded random request sequences for `run` and `spent`.
-/

namespace TokenBucket.Vectors
open Lean Conformance

deriving instance ToJson for Config
deriving instance ToJson for State
deriving instance ToJson for Decision

def configs : List Config := Id.run do
  let mut out := []
  for capacity in [0, 1, 3, 5] do
    for refillPerTick in [0, 1, 2] do
      out := out ++ [{ capacity := capacity, refillPerTick := refillPerTick }]
  return out

def states : List State := Id.run do
  let mut out := []
  for tokens in [0, 2, 7] do
    for lastTick in [0, 4, 10] do
      out := out ++ [{ tokens := tokens, lastTick := lastTick }]
  return out

def nows : List Nat := [0, 3, 4, 10, 15]
def costs : List Nat := [0, 1, 3, 6]

def refillCases : List (List Json × Json) := Id.run do
  let mut out := []
  for cfg in configs do
    for s in states do
      for now in nows do
        out := out ++ [([toJson cfg, toJson s, toJson now], toJson (refill cfg s now))]
  return out

def stepCases : List (List Json × Json) := Id.run do
  let mut out := []
  for cfg in configs do
    for s in states do
      for now in [0, 4, 15] do
        for cost in costs do
          out := out ++ [([toJson cfg, toJson s, toJson now, toJson cost],
            toJson (step cfg s now cost))]
  return out

/-- A seeded request sequence. Times drift forwards but sometimes jump back. -/
def requests (g : SplitMix64) (len : Nat) : List (Nat × Nat) × SplitMix64 := Id.run do
  let mut g := g
  let mut t := 0
  let mut out := []
  for _ in [0:len] do
    let (dt, g1) := g.below 4
    let (back, g2) := g1.below 5
    let (cost, g3) := g2.below 4
    g := g3
    -- One request in five arrives with a timestamp two ticks in the past.
    t := if back = 0 then t - 2 else t + dt
    out := out ++ [(t, cost)]
  return (out, g)

def runCases : List (List Json × Json) × List (List Json × Json) := Id.run do
  let mut g : SplitMix64 := ⟨20261214⟩
  let mut runs := []
  let mut spends := []
  for cfg in configs do
    for len in [0, 1, 5, 20] do
      let (reqs, g') := requests g len
      g := g'
      let s := cfg.init 0
      let args := [toJson cfg, toJson s, toJson reqs]
      runs := runs ++ [(args, toJson (run cfg s reqs))]
      spends := spends ++ [(args, toJson (spent cfg s reqs))]
  return (runs, spends)

end TokenBucket.Vectors

open TokenBucket.Vectors Conformance in
def main : IO Unit :=
  emit (family "refill" refillCases ++ family "step" stepCases
    ++ family "run" runCases.1 ++ family "spent" runCases.2)
