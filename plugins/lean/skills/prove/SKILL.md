---
name: prove
description: Prove Lean 4 theorems and audit what each proof rests on, without sorry, native_decide or new axioms, with every proof checked by Lean rather than by eye. Use whenever someone asks for a Lean proof or to fill in a sorry, even one short theorem pasted into the chat; when theorems in an outline are still marked sorry or "stated"; when a proof broke after a model change; or before anyone claims a property is proven.
argument-hint: "[file or theorem names]"
---

# Prove an outline's theorems

A theorem counts as proven when the kernel checks it and its axioms are only
`propext`, `Classical.choice` and `Quot.sound`. Anything else is stated,
checked or sampled, and the outline's assurance ledger must say so.

## Steps

1. **List what is open.** Find the theorems with `sorry` or `admit`
   (`python3 "${CLAUDE_PLUGIN_ROOT}/hooks/proof_guard.py" <files>` lists them
   with line numbers, ignoring comments and strings). Order them so lemmas
   come before the theorems that use them.

2. **Check each statement before proving it.** Evaluate both sides on small
   inputs with `#eval`, or `#guard` a bounded version. If it is false, stop
   and report the counterexample: the model or the statement needs a decision
   from the user, not a cleverer proof.

3. **Prove it**, checking after every edit with the project's command
   (`lake env lean Pkg/Spec.lean`, `lake build`, or
   `bazel build //pkg:lib`). Read the goal from the error output. The
   cookbook below covers most outline proofs.

4. **Delegate hard theorems.** For a theorem that resists a few attempts, use
   the `lean-prover` agent with the file, the theorem name and the build
   command. Independent theorems can go to separate agents at once; give each
   only its theorem. Check what comes back by running the build yourself.

5. **Audit the axioms** of each headline theorem: `#print axioms Pkg.thm` in a
   scratch file, or with Bazel a `lean_axiom_test` listing the theorems
   (`lean-project` skill). `sorryAx` means a gap remains; `Lean.ofReduceBool`
   means `native_decide` was used somewhere underneath.

6. **Update the ledger** in `Spec.lean` and report each theorem as proven,
   checked, or still stated, with the literal build and audit output.

## Rules

- Never weaken a statement, add a hypothesis, or change the model to make a
  proof go through without the user's agreement. Those change what is
  claimed.
- Never use `native_decide` or `decide +native`, `sorry`, `admit`, or a new
  `axiom` in a proof that will be reported as proven.
- If a full proof is out of reach, a kernel-checked bounded version
  (`example : ∀ n < 50, P n := by decide`) is acceptable as "checked", with
  the bound stated in the ledger.

## Cookbook

| Goal shape | Try |
|---|---|
| Linear arithmetic over `Nat`/`Int`: `+`, `-`, constant `*`, `≤`, `<`, `min`, `max` | `omega` (after unfolding definitions) |
| A definition applied to arguments | `simp only [f]`, `unfold f`, or `rw [f]` |
| `if c then a else b` in the goal | `by_cases h : c` then `simp [h]`; or `split` |
| `simp` leaves `if True then a else b` | `simp only [↓reduceIte]` |
| A `let` or `match` inside a definition blocks `omega` | prove one lemma per branch (`step_of_le`, `step_of_not_le`) and `rw` with it |
| A recursive function over a list with an accumulator or state | `induction xs generalizing s` with `cases`/`simp` on the head |
| Two readings of the same subterm need relating | `generalize h : t = x` and reason about `x` |
| A multiplication by a variable | `Nat.mul_add`, `Nat.mul_le_mul_left`; `omega` handles only constants |
| Arrays: `size` after `modify`, `set`, `push` | `simp [Array.size_modify]` and friends; `simp?` suggests lemma names |
| A small finite fact about concrete values | `decide` (kernel-checked), or `simp` / `rfl` |
| `decide` fails or times out | the instance does not reduce (e.g. `String` equality, `List.mergeSort`): prove with `simp` or split into smaller facts |
| The goal is true by computation on closed terms | `rfl`, then `decide`, then `simp` |

`exact?`, `apply?` and `simp?` search for lemmas; keep the lemma they find,
not the search tactic. With Mathlib available, `positivity`, `linarith`,
`nlinarith`, `ring` and `norm_num` cover more arithmetic.
