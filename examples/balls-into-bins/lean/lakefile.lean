import Lake
open Lake DSL

/-! Lake build for readers without Bazel. The Bazel build (`BUILD.bazel`) compiles
the same sources with rules_lean and does not read this file. -/

package «balls-into-bins» where
  leanOptions := #[⟨`autoImplicit, false⟩]

lean_lib Conformance

@[default_target]
lean_lib BallsIntoBins

/-- `lake exe vectors > ../vectors/balls_into_bins.jsonl` -/
lean_exe vectors where
  root := `BallsIntoBins.Vectors

/-- `lake exe design > ../vectors/design.json` -/
lean_exe design where
  root := `BallsIntoBins.Design
