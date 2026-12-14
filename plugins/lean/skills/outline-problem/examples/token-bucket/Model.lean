/-!
# Token bucket rate limiter: reference model

## Problem card

A service admits requests against a budget of tokens. The bucket holds at most
`capacity` tokens and gains `refillPerTick` tokens per elapsed clock tick. A
request with cost `c` is allowed when the bucket holds at least `c` tokens after
refilling; an allowed request spends `c` tokens, a denied one spends nothing.

- Inputs: a configuration, the current state, and a request `(now, cost)`.
- Output: a decision and the next state.
- Clock skew: `now` may be earlier than the last tick seen. Elapsed time then
  counts as zero and the last tick does not move backwards.
- Out of scope: concurrency, persistence, fractional tokens.

This module is the translation unit: every definition here is total and
computable, so it can be run to produce conformance vectors and translated to
Python and TypeScript.
-/

namespace TokenBucket

/-- Static configuration of one bucket. -/
structure Config where
  capacity : Nat
  refillPerTick : Nat
  deriving Repr, DecidableEq

/-- Mutable state of one bucket. -/
structure State where
  tokens : Nat
  lastTick : Nat
  deriving Repr, DecidableEq

/-- The outcome of one request. -/
inductive Decision where
  | allow
  | deny
  deriving Repr, DecidableEq

/-- A full bucket whose clock starts at `now`. -/
def Config.init (cfg : Config) (now : Nat) : State :=
  { tokens := cfg.capacity, lastTick := now }

/-- Add the tokens earned since `s.lastTick`, capped at `capacity`.

`now - s.lastTick` is natural-number subtraction: it is `0` when the clock
moved backwards. Translations must reproduce that truncation. -/
def refill (cfg : Config) (s : State) (now : Nat) : State :=
  { tokens := min cfg.capacity (s.tokens + cfg.refillPerTick * (now - s.lastTick))
    lastTick := max s.lastTick now }

/-- Decide one request of `cost` tokens arriving at `now`. -/
def step (cfg : Config) (s : State) (now cost : Nat) : Decision × State :=
  let s' := refill cfg s now
  if cost ≤ s'.tokens then
    (.allow, { s' with tokens := s'.tokens - cost })
  else
    (.deny, s')

/-- Decide a sequence of `(now, cost)` requests, threading the state. -/
def run (cfg : Config) (s : State) : List (Nat × Nat) → List Decision × State
  | [] => ([], s)
  | (now, cost) :: rest =>
    let p := step cfg s now cost
    let q := run cfg p.2 rest
    (p.1 :: q.1, q.2)

/-- Total cost of the requests that `run` allows. -/
def spent (cfg : Config) (s : State) : List (Nat × Nat) → Nat
  | [] => 0
  | (now, cost) :: rest =>
    let p := step cfg s now cost
    (if p.1 = .allow then cost else 0) + spent cfg p.2 rest

end TokenBucket
