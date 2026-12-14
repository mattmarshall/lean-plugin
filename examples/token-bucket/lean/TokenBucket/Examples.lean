import TokenBucket.Model

/-!
# Token bucket rate limiter: worked examples

Small, hand-checkable cases. Each `#guard` runs when the module compiles, and
each `example … := by decide` is checked by the kernel. These are the first
rows anyone translating the model should reproduce.
-/

namespace TokenBucket

private def cfg : Config := { capacity := 3, refillPerTick := 1 }

-- A full bucket admits a request that fits and keeps the remainder.
#guard step cfg (cfg.init 0) 0 2 == (.allow, { tokens := 1, lastTick := 0 })

-- A request larger than the remaining tokens is denied and spends nothing.
#guard step cfg { tokens := 1, lastTick := 0 } 0 2 == (.deny, { tokens := 1, lastTick := 0 })

-- Refill is capped at capacity no matter how long the bucket sat idle.
example : (refill cfg { tokens := 0, lastTick := 0 } 100).tokens = 3 := by decide

-- Clock skew: an earlier `now` earns nothing and does not rewind the clock.
example : refill cfg { tokens := 1, lastTick := 10 } 4 = { tokens := 1, lastTick := 10 } := by
  decide

-- A burst drains the bucket, then one tick later exactly one token is back.
#guard (run cfg (cfg.init 0) [(0, 1), (0, 1), (0, 1), (0, 1), (1, 1), (1, 1)]).1
  == [.allow, .allow, .allow, .deny, .allow, .deny]

end TokenBucket
