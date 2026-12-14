import Lake
open Lake DSL

/-! Deps-only Lake workspace for rules_lean's `lake.workspace` extension. It
exists to give Bazel a hermetic Lean toolchain; the examples' own code is built
by `lean_library`/`lean_test` targets, not by Lake. No `require`s: the examples
use Lean core only. Add Mathlib here (with `cache_roots` in MODULE.bazel) only
when an example imports it. -/

package «lean-plugin-examples» where
