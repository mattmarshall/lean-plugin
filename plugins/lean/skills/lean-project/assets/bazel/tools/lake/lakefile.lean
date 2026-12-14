import Lake
open Lake DSL

/-! Deps-only Lake workspace for rules_lean's `lake.workspace` extension. It
gives Bazel a Lean toolchain and fetches Lake packages; your own code is built
by `lean_library` targets, so declare no `lean_lib` here. -/

package «my-project-deps» where

-- Pick the Mathlib tag that matches lean-toolchain, then run `lake update`
-- in this directory and commit lake-manifest.json.
-- require mathlib from git "https://github.com/leanprover-community/mathlib4.git" @ "v4.30.0-rc2"
