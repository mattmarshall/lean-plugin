import TokenBucket.Model

/-!
# Token bucket rate limiter: properties

Each claim here is a kernel-checked theorem. The Bazel target
`//examples/token-bucket/lean:axioms_test` audits that none of them depends on
`sorryAx` or `Lean.ofReduceBool`.

| Property | Assurance |
|---|---|
| The bucket never exceeds its capacity | proved (`step_inv`, `run_inv`) |
| The clock never moves backwards | proved (`step_lastTick_mono`, `run_lastTick_mono`) |
| A request is allowed exactly when it fits after refill | proved (`step_allow_iff`) |
| Burst bound: allowed cost ≤ capacity + refill × elapsed | proved (`burst_bound`) |
-/

namespace TokenBucket

/-- The state invariant: the bucket holds at most `capacity` tokens. -/
def Inv (cfg : Config) (s : State) : Prop := s.tokens ≤ cfg.capacity

/-- Unfolding `step` when the request fits. -/
theorem step_of_le {cfg : Config} {s : State} {now cost : Nat}
    (h : cost ≤ (refill cfg s now).tokens) :
    step cfg s now cost =
      (.allow, { refill cfg s now with tokens := (refill cfg s now).tokens - cost }) := by
  simp [step, h]

/-- Unfolding `step` when the request does not fit. -/
theorem step_of_not_le {cfg : Config} {s : State} {now cost : Nat}
    (h : ¬ cost ≤ (refill cfg s now).tokens) :
    step cfg s now cost = (.deny, refill cfg s now) := by
  simp [step, h]

theorem refill_inv (cfg : Config) (s : State) (now : Nat) :
    Inv cfg (refill cfg s now) := by
  simp only [Inv, refill]
  exact Nat.min_le_left _ _

theorem step_inv (cfg : Config) (s : State) (now cost : Nat) :
    Inv cfg (step cfg s now cost).2 := by
  have hInv := refill_inv cfg s now
  simp only [Inv] at hInv ⊢
  by_cases h : cost ≤ (refill cfg s now).tokens
  · rw [step_of_le h]; simp only; omega
  · rw [step_of_not_le h]; exact hInv

theorem step_allow_iff (cfg : Config) (s : State) (now cost : Nat) :
    (step cfg s now cost).1 = .allow ↔ cost ≤ (refill cfg s now).tokens := by
  by_cases h : cost ≤ (refill cfg s now).tokens
  · simp [step_of_le h, h]
  · simp [step_of_not_le h, h]

theorem refill_lastTick (cfg : Config) (s : State) (now : Nat) :
    (refill cfg s now).lastTick = max s.lastTick now := rfl

theorem step_lastTick (cfg : Config) (s : State) (now cost : Nat) :
    (step cfg s now cost).2.lastTick = max s.lastTick now := by
  by_cases h : cost ≤ (refill cfg s now).tokens
  · rw [step_of_le h]; rfl
  · rw [step_of_not_le h]; rfl

theorem step_lastTick_mono (cfg : Config) (s : State) (now cost : Nat) :
    s.lastTick ≤ (step cfg s now cost).2.lastTick := by
  rw [step_lastTick]
  exact Nat.le_max_left _ _

theorem run_inv (cfg : Config) (s : State) (reqs : List (Nat × Nat)) (h : Inv cfg s) :
    Inv cfg (run cfg s reqs).2 := by
  induction reqs generalizing s with
  | nil => exact h
  | cons r rest ih =>
    obtain ⟨now, cost⟩ := r
    exact ih _ (step_inv cfg s now cost)

theorem run_lastTick_mono (cfg : Config) (s : State) (reqs : List (Nat × Nat)) :
    s.lastTick ≤ (run cfg s reqs).2.lastTick := by
  induction reqs generalizing s with
  | nil => exact Nat.le_refl _
  | cons r rest ih =>
    obtain ⟨now, cost⟩ := r
    exact Nat.le_trans (step_lastTick_mono cfg s now cost) (ih _)

/-- One step's accounting: what it allows plus what it leaves behind is at most
what it started with plus the refill earned over the ticks it advanced. -/
theorem step_accounting (cfg : Config) (s : State) (now cost : Nat) :
    (if (step cfg s now cost).1 = .allow then cost else 0) + (step cfg s now cost).2.tokens
      ≤ s.tokens + cfg.refillPerTick * ((step cfg s now cost).2.lastTick - s.lastTick) := by
  rw [step_lastTick]
  have hElapsed : max s.lastTick now - s.lastTick = now - s.lastTick := by omega
  rw [hElapsed]
  have hRefill : (refill cfg s now).tokens ≤ s.tokens + cfg.refillPerTick * (now - s.lastTick) := by
    simp only [refill]
    exact Nat.min_le_right _ _
  by_cases h : cost ≤ (refill cfg s now).tokens
  · rw [step_of_le h]; simp only [↓reduceIte]; omega
  · rw [step_of_not_le h]; simp only [reduceCtorEq, if_false]; omega

/-- Over any run, allowed cost plus remaining tokens is bounded by the starting
tokens plus the refill earned over the elapsed ticks. -/
theorem run_accounting (cfg : Config) (s : State) (reqs : List (Nat × Nat)) :
    spent cfg s reqs + (run cfg s reqs).2.tokens
      ≤ s.tokens + cfg.refillPerTick * ((run cfg s reqs).2.lastTick - s.lastTick) := by
  induction reqs generalizing s with
  | nil => simp [spent, run]
  | cons r rest ih =>
    obtain ⟨now, cost⟩ := r
    simp only [spent, run]
    have hStep := step_accounting cfg s now cost
    have hRest := ih (step cfg s now cost).2
    have hMono1 := step_lastTick_mono cfg s now cost
    have hMono2 := run_lastTick_mono cfg (step cfg s now cost).2 rest
    -- Name the clock readings so the products become linear atoms for `omega`.
    generalize (step cfg s now cost).2.lastTick = t1 at *
    generalize (run cfg (step cfg s now cost).2 rest).2.lastTick = t2 at *
    have hSplit : t2 - s.lastTick = (t1 - s.lastTick) + (t2 - t1) := by omega
    rw [hSplit, Nat.mul_add]
    omega

/-- **Burst bound.** Starting from a valid state, a run never admits more than
`capacity + refillPerTick × elapsed` tokens of work. -/
theorem burst_bound (cfg : Config) (s : State) (reqs : List (Nat × Nat)) (h : Inv cfg s) :
    spent cfg s reqs
      ≤ cfg.capacity + cfg.refillPerTick * ((run cfg s reqs).2.lastTick - s.lastTick) := by
  have := run_accounting cfg s reqs
  simp only [Inv] at h
  omega

end TokenBucket
