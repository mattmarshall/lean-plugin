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
- `plugins/lean/evals/` holds `claude plugin eval` cases. They do not run in
  CI: every run bills the account of whoever starts it, results vary from run
  to run, and this public repository keeps no API credential. Run them
  locally after changing a skill's description, a template or an asset, and
  before a release:
  - Skill triggering, 7 cases of 3 runs, reading tools only (about $5, a few
    minutes): `claude plugin eval plugins/lean --tag trigger --ablation none -j 4 --no-publish`
  - End to end from an empty folder, one run (about $3 and 15 minutes; the
    limit is an hour): `tools/eval_e2e.sh`. It grants the hosts in the
    plugin's `network.hosts` and runs the case's scaffold, which downloads
    Bazel into the eval HOME and puts Bazel in batch mode for the eval's
    sandbox. The eval refuses writes to `.bazelrc` and `.bazelversion`, so
    Claude cannot copy those two template files there; expect it to pin
    rules_lean and rules_lang with `archive_override` instead of the tbzl
    registry flag.
  Results go to `plugins/lean/evals/results/`, which git ignores.
- `plugins/lean/skills/lean-project/assets/bazel/bazelversion` equals
  `.bazelversion` (CI compares them), so the template pins the Bazel version
  this repository tests.
- Release: bump `version` in `plugins/lean/.claude-plugin/plugin.json` and
  in the `lean` entry of `.claude-plugin/marketplace.json` together (strict
  validation fails when they differ), and add a `CHANGELOG.md` section headed
  `## <version> (<date>)`. Installed copies update only when the version
  changes, so CI fails a pull request that changes `plugins/lean/` (other
  than `evals/`) without a bump (`tools/release/check_version.sh`). Once
  every check passes on `main`, CI's `release` job tags the commit
  `v<version>` and publishes a GitHub release with that CHANGELOG section as
  its notes. Nothing is tagged by hand.
- Use American English. Records that cross a process, language or file
  boundary get a `.proto` schema (see `plugins/lean/skills/translate/assets/proto/`).
