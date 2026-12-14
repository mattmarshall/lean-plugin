---
name: lean-project
description: Set up or repair a Lean 4 project built with Bazel (rules_lean) or Lake - toolchain pinning, Mathlib and other Lake packages, proof gates (forbid_sorry, lean_axiom_test), emitted files (lean_regen_test), and the editor language server. Use when starting a Lean project, adding Lean to an existing Bazel repository, upgrading Lean or rules_lean, or when a Lean build is slow, broken or not failing when it should.
argument-hint: "[bazel|lake] [directory]"
---

# Lean project setup

## Choose the build

| Situation | Build |
|---|---|
| The repository already uses Bazel, or Lean output feeds other languages (vectors, rules_lang contracts) | Bazel with rules_lean |
| A standalone Lean project, or readers without Bazel | Lake |
| Both audiences | Both over the same sources: Bazel for CI and cross-language tests, a `lakefile.lean` for `lake build` and the editor |

Templates are in `${CLAUDE_SKILL_DIR}/assets/`. Copy them and replace
`my_project` and `MyProject`.

## Bazel with rules_lean

1. `.bazelrc` (`assets/bazel/bazelrc`): the tbzl registry first, then the
   Bazel Central Registry. `.bazelversion` (`assets/bazel/bazelversion`): the
   Bazel version the templates are tested with, so bazelisk does not fetch
   whatever is latest.
2. `MODULE.bazel` (`assets/bazel/MODULE.bazel`): `rules_lean` 0.7.3 or later,
   the `lake` extension and `register_toolchains`. In a module other modules
   depend on, add `dev_dependency = True` to the `lake` extension and to
   `register_toolchains`, so consumers do not download your Lean toolchain.
3. `tools/lake/` (`assets/bazel/tools/lake/`): `lean-toolchain`, a
   deps-only `lakefile.lean` (no `lean_lib` for your own code) and a
   `lake-manifest.json`. With dependencies, generate the manifest with
   `lake update` and commit it.
4. `.bazelignore`: every `.lake` directory, so Lake's build output never
   becomes a Bazel package.
5. `BUILD.bazel` (`assets/bazel/BUILD.bazel`): a `lean_library` per module
   tree, a `lean_axiom_test` for the headline theorems, and a
   `lean_regen_test` per file Lean prints.
6. Editor: `assets/bazel/lakefile.lean` at the repository root, with
   `srcDir` set to the package from step 5, and a copy of
   `tools/lake/lean-toolchain` next to it (see "Editor and Claude's language
   server" below).
7. Build and test: `bazel build //...` and `bazel test //...`. Paste the
   output.

Rules (rules_lean 0.7.3):

| Rule | Use |
|---|---|
| `lean_library(srcs, deps)` | compile modules; module paths follow file paths from the package |
| `lean_test(srcs, entry, deps)` | passes when the entry compiles (`#guard` and `example` run at compile time) |
| `lean_axiom_test(theorems, deps, imports)` or `(theorems, srcs)` | fails when a theorem's axioms leave the allowlist (default `propext`, `Classical.choice`, `Quot.sound`) |
| `lean_emit(srcs, entry, out, deps, data)` | run `main` and capture stdout as a file |
| `lean_regen_test(name, srcs, entry, expected, out, deps)` | `<name>_emit` plus a diff test against the committed copy |
| `lean_binary`, `lean_main_test` | build or run an executable |
| `lean_prebuilt_library`, `lean_imported_library`, `lean_olean_archive` | consume or ship prebuilt `.olean` files |

`forbid_sorry` defaults to `True` since rules_lean 0.7.0: a `sorry` fails the
build. Set it to `False` only on a scratch target that is deliberately
mid-proof, never on one that publishes theorems. Before 0.7.0, `sorry` builds
were green; upgrade any project still on 0.6 or older.

## Lake

`assets/lake/lakefile.lean` and `assets/lake/lean-toolchain`:

```sh
lake build                       # compile, run #guard, check proofs
lake env lean MyProject/Spec.lean   # check one file
lake exe vectors > vectors/my_project.jsonl
```

Lake does not fail on `sorry` by default. In CI, fail on the warning:
`lake build 2>&1 | tee build.log; ! grep -q "declaration uses 'sorry'" build.log`,
and audit axioms with a small file of `#print axioms` lines.

## Mathlib

Add `require mathlib from git "https://github.com/leanprover-community/mathlib4.git" @ "<tag>"`
to the deps-only lakefile, choosing the Mathlib tag that matches your
`lean-toolchain`, run `lake update`, and depend on `@<workspace>//:mathlib`.
rules_lean fetches Mathlib's prebuilt `.olean` cache. To download less, set
`cache_roots` on `lake.workspace` to the Mathlib modules you import. Packages
outside Mathlib's cache need `allow_source_build = True`.

## Editor and Claude's language server

The plugin starts `lake serve` in the project root for `.lean` files. It needs
`lake` on `PATH` (install with [elan](https://github.com/leanprover/elan)) and
two files at the root:

- `lakefile.lean`, to resolve imports. A Bazel-only project keeps
  `assets/bazel/lakefile.lean` for this, with `srcDir` set to the Bazel package
  that holds the Lean modules. Without `srcDir`, every file reports
  "`lake setup-file` failed" instead of its real diagnostics.
- `lean-toolchain`, so elan starts the Lean version the project pins. In a
  Bazel project, copy `tools/lake/lean-toolchain`. Without it elan runs its
  default toolchain, which disagrees with Bazel and cannot load `.olean` files
  built by another version.

`lake serve` writes `.lake/` and `lake-manifest.json` at the root;
`.bazelignore` already lists `.lake`, and `.lake/` belongs in `.gitignore`.

## Pitfalls

| Symptom | Cause and fix |
|---|---|
| `failed to read file … .olean, invalid header` or unknown module from a prebuilt library | `.olean` files load only in the Lean version and platform that wrote them. Pin one version in `lean-toolchain` and match every prebuilt input to it. rules_lang 0.7.0's atlas needs `v4.30.0-rc2`. |
| A Lean version downloads with a warning | rules_lean pins checksums for `v4.29.1`, `v4.30.0-rc2` and `v4.32.2`; others are unverified. |
| `lean_emit` or `lean_regen_test` is slow | Its `srcs` are compiled again in every action. Keep only the entry in `srcs`; pass the rest as a `lean_library` in `deps`. |
| `decide` fails or runs out of heartbeats | The decision procedure does not reduce in the kernel (for example `String` equality, `List.mergeSort`) or the instance is too large. Prove with `simp` or split the claim; do not switch to `native_decide`. |
| Bazel sees packages under `.lake` | Add the `.lake` directories to `.bazelignore`. |
| No `linux_arm64` rules_lang atlas | Build Lean targets on x86_64 or macOS arm64. |
| A structure literal `{ a, b }` fails to elaborate | It can parse as a set. Write `{ a := a, b := b }`. |
