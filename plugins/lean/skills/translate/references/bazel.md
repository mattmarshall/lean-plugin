# Bazel wiring for a checked translation

One package per language next to the Lean package:

```
pkg/
  lean/        BUILD.bazel: lean_library, lean_axiom_test, lean_regen_test, gnomon_emit
  vectors/     pkg.jsonl (committed), BUILD.bazel: exports_files
  python/      the port, conformance test, BUILD.bazel: py_test
  typescript/  the port, conformance test, BUILD.bazel: sh_test with Node
```

## Lean package

```python
load("@rules_lean//lean:lean.bzl", "lean_axiom_test", "lean_library", "lean_regen_test")

lean_library(
    name = "conformance",
    srcs = glob(["Conformance/*.lean"]),
)

lean_library(
    name = "model",
    srcs = glob(["Pkg/*.lean"], exclude = ["Pkg/Vectors.lean"]),
    deps = [":conformance"],  # when the model uses SplitMix64
)

lean_axiom_test(
    name = "axioms_test",
    imports = ["Pkg.Spec"],
    theorems = ["Pkg.headline_theorem"],
    deps = [":model"],
)

# Creates :vectors_emit (Lean's fresh output) and a diff test against the
# committed copy that the ports read outside Bazel.
lean_regen_test(
    name = "vectors",
    srcs = ["Pkg/Vectors.lean"],
    entry = "Pkg/Vectors.lean",
    expected = "//pkg/vectors:pkg.jsonl",
    out = "pkg.jsonl",
    deps = [":conformance", ":model"],
)
```

- Keep `srcs` of `lean_regen_test` and `lean_emit` to the entry file and pass
  everything else as prebuilt `deps`. Their `srcs` are compiled again in each
  action.
- The port tests depend on `:vectors_emit`, not the committed copy, so a
  model change cannot pass against stale vectors. The `vectors` test then
  fails until the committed copy is regenerated:
  `bazel build //pkg/lean:vectors_emit && cp bazel-bin/pkg/lean/pkg.jsonl pkg/vectors/`.
- `forbid_sorry` (default since rules_lean 0.7.0) makes a `sorry` anywhere in
  these targets a build failure.

## Ports

Python: `py_test` with `data = ["//pkg/lean:vectors_emit"]` and
`env = {"CONFORMANCE_VECTORS": "$(rootpath //pkg/lean:vectors_emit)"}`
(`python.md`). TypeScript: an `sh_test` that runs the hermetic Node from
rules_nodejs on the test file, with the same `data` and `env`
(`typescript.md`).

## Mutation tests

Copy `assets/mutation/mutation_test.py` to `tools/mutation/` with a
`BUILD.bazel` that says `exports_files(["mutation_test.py"])`, then add a test
per port:

```python
py_test(
    name = "mutation_test",
    srcs = ["//tools/mutation:mutation_test.py"],
    args = [
        "--mutations", "$(rootpath mutations.json)",
        "--port-dir", "pkg/python",  # the port's package, from the workspace root
        "--abs-env", "CONFORMANCE_VECTORS",
        "--", "{python}", "test_conformance.py",
        # TypeScript: "--", "{abs:$(rootpath @nodejs//:node_bin)}", "--test", "conformance.test.ts",
    ],
    data = SRCS + ["mutations.json", "//pkg/lean:vectors_emit"],
    env = {"CONFORMANCE_VECTORS": "$(rootpath //pkg/lean:vectors_emit)"},
    main = "//tools/mutation:mutation_test.py",
)
```

## Without Bazel

Lake builds the same Lean sources:

```lean
-- lakefile.lean
import Lake
open Lake DSL

package «pkg» where
  leanOptions := #[⟨`autoImplicit, false⟩]

lean_lib Conformance

@[default_target]
lean_lib Pkg

lean_exe vectors where
  root := `Pkg.Vectors
```

```sh
lake build
lake exe vectors > ../vectors/pkg.jsonl
git diff --exit-code ../vectors/pkg.jsonl   # in CI: fails when stale
(cd ../python && python3 test_conformance.py)
(cd ../typescript && node --test conformance.test.ts)
```

Both build paths should produce byte-identical vector files; check that once
with `cmp` when setting up a project.
