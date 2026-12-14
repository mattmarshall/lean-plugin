import Lake
open Lake DSL

/-! For the editor and Claude's language server only: `lake serve` resolves
imports through a lakefile at the repository root. Bazel builds the sources and
does not read this file.

- `srcDir` is the Bazel package that holds the Lean modules, so module names
  resolve as they do for rules_lean (my_project/MyProject/Model.lean is
  `MyProject.Model`). Without it, every file fails with "lake setup-file failed".
- Keep a copy of tools/lake/lean-toolchain next to this file, so elan starts the
  Lean version Bazel uses instead of its default. -/

package «my-project» where
  srcDir := "my_project"
  leanOptions := #[⟨`autoImplicit, false⟩]

-- The same Lake packages as tools/lake/lakefile.lean, so their imports resolve.
-- require mathlib from git "https://github.com/leanprover-community/mathlib4.git" @ "v4.30.0-rc2"

-- Copied from the translate skill's assets when the project emits vectors.
lean_lib Conformance

lean_lib MyProject
