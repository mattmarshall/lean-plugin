# Working in this repository

- `plugins/lean/` is the plugin users install. It has no Bazel packages; its
  files belong to the root package.
- `examples/` holds the worked examples as a user's project would lay them
  out. Bazel builds and tests every one: proofs, axiom audits, vectors Lean
  emits, Python and TypeScript ports, mutation tests and rules_lang contracts.
- The plugin ships copies of example and asset files. `//:assets_in_sync_test`
  requires each copy to equal its original byte for byte, so change both
  together (`BUILD.bazel` at the root lists the pairs).
- Generated files are committed and checked: vector files and `design.json`
  by `lean_regen_test`, `contract.py` and `contract.ts` by `diff_test`, and
  `results/results.json` by the runners' `--check` mode. Each failure message
  says how to regenerate.
- A mutation that survives `mutation_test` means the vectors are too weak. Add
  vectors; do not delete the mutation.
- Before a change: `bazel test //...` and
  `python3 plugins/lean/hooks/proof_guard.py $(git ls-files '*.lean')`.
  After changing the plugin: `claude plugin validate --strict --profile directory plugins/lean`
  and `claude plugin validate --strict .claude-plugin/marketplace.json`.
- Release: bump `version` in `plugins/lean/.claude-plugin/plugin.json` and
  in the `lean` entry of `.claude-plugin/marketplace.json` together (strict
  validation fails when they differ), and add a `CHANGELOG.md` section.
- Use American English. Records that cross a process, language or file
  boundary get a `.proto` schema (see `plugins/lean/skills/translate/assets/proto/`).
