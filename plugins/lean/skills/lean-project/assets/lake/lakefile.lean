import Lake
open Lake DSL

/-! Lake build for the outline. With Bazel as well, this file serves the editor
and readers without Bazel; Bazel builds the same sources and does not read it. -/

package «my-project» where
  leanOptions := #[⟨`autoImplicit, false⟩]

-- require mathlib from git "https://github.com/leanprover-community/mathlib4.git" @ "v4.30.0-rc2"

-- Copied from the translate skill's assets when the project emits vectors.
lean_lib Conformance

@[default_target]
lean_lib MyProject

/-- `lake exe vectors > ../vectors/my_project.jsonl` -/
lean_exe vectors where
  root := `MyProject.Vectors
