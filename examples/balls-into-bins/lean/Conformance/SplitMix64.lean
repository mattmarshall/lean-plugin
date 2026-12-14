/-!
# SplitMix64

A small, well-known pseudo-random generator (Steele, Lea & Flood, 2014) with
exact ports in `splitmix64.py` and `splitmix64.ts`. Use it wherever a Lean model
or experiment needs randomness that Python and TypeScript must reproduce bit for
bit. Arithmetic is `UInt64`, so it wraps modulo 2^64 in every language.

Seed 0 produces `0xE220A8397B1DCDAF` first; `first_output_seed0` checks this
in the kernel, so a transcription error here fails the build.
-/

namespace Conformance

structure SplitMix64 where
  state : UInt64
  deriving Repr, DecidableEq

namespace SplitMix64

def gamma : UInt64 := 0x9E3779B97F4A7C15

/-- The next 64-bit output and the advanced generator. -/
def next (g : SplitMix64) : UInt64 × SplitMix64 :=
  let s := g.state + gamma
  let z := (s ^^^ (s >>> 30)) * 0xBF58476D1CE4E5B9
  let z := (z ^^^ (z >>> 27)) * 0x94D049BB133111EB
  (z ^^^ (z >>> 31), ⟨s⟩)

/-- A value in `[0, n)` by reduction modulo `n` (`0` when `n = 0`).

The modulo bias is below `n / 2^64`, which is negligible for the sizes an
experiment uses; ports must use the same reduction to stay bit-identical. -/
def below (g : SplitMix64) (n : Nat) : Nat × SplitMix64 :=
  let (z, g') := g.next
  (if n = 0 then 0 else z.toNat % n, g')

/-- The first `k` outputs. -/
def take (g : SplitMix64) : Nat → List UInt64
  | 0 => []
  | k + 1 => let (z, g') := g.next; z :: take g' k

theorem first_output_seed0 : (SplitMix64.mk 0).next.1 = 0xE220A8397B1DCDAF := by
  decide

end SplitMix64
end Conformance
