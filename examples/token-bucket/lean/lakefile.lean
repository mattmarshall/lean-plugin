import Lake
open Lake DSL

/-! Lake build for readers without Bazel. The Bazel build (`BUILD.bazel`) compiles
the same sources with rules_lean and does not read this file. -/

package «token-bucket» where
  leanOptions := #[⟨`autoImplicit, false⟩]

lean_lib Conformance

@[default_target]
lean_lib TokenBucket

/-- `lake exe vectors > ../vectors/token_bucket.jsonl` -/
lean_exe vectors where
  root := `TokenBucket.Vectors
