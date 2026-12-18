# Changelog

## 0.2.2 (2026-12-14)

- `plugin.json` names the plugin's icon and links its documentation and
  issue tracker, for the Claude plugin directory listing.
- The README explains updating: auto-update is off by default for
  marketplaces added from GitHub.
- Releases are tagged `v<version>` and published on GitHub with their
  CHANGELOG section, so you can pin one:
  `/plugin marketplace add mattmarshall/lean-plugin#v0.2.2`.

## 0.2.1 (2026-12-14)

- `lean-project`: a Bazel-only project gets `assets/bazel/lakefile.lean` at
  its root, with `srcDir` set to the Lean package, plus a copy of
  `tools/lake/lean-toolchain`. Without them `lake serve` failed on every
  file with "`lake setup-file` failed", and elan started its default Lean
  instead of the pinned one.
- `lean-project`: the Bazel template pins Bazel with `assets/bazel/bazelversion`
  (9.1.0, the version this repository tests).
- `prove` and `audit` descriptions name the pasted-snippet case, so a short
  theorem or a pasted claim loads the skill instead of being answered by eye.
- `network.hosts` adds the hosts a cold Bazel build of a plugin project
  reaches: GitHub's archive and release downloads, the Bazel mirror and
  releases, and nodejs.org.
- `claude plugin eval` suite in `plugins/lean/evals/`: a triggering case per
  skill, a negative case, and an end-to-end case that builds a new
  Lean-checked project from an empty folder.

## 0.2.0 (2026-12-14)

Requires rules_lang 0.7.0 for `gnomon_emit` contracts.

- Python contracts use rules_lang's built-in `target = "python"`. The
  plugin's own renderer, `LirPython.lean`, is removed from the translate
  skill's assets; the emitted `contract.py` is unchanged.
- rules_lang 0.7.0 pins atlas 0.3.6, which escapes TypeScript string
  literals and indents interface members. The token bucket's `contract.ts`
  is regenerated; only its indentation changed.
- `references/rules-lang.md` drops the string-escaping caveat and points to
  the new opt-in erasable TypeScript toolchain for `.enumDecl` under Node's
  type stripping.
- The marketplace entry now states the plugin version.

## 0.1.0 (2026-12-14)

First release of the `lean` plugin.

- Skills: `outline-problem`, `outline-experiment`, `translate`, `prove`,
  `audit`, `lean-project`.
- `lean-prover` agent.
- Proof guard hook (PostToolUse on `.lean` edits) with a CLI audit mode.
- Lean language server through `lake serve`.
- Translation assets: the Lean `Conformance` library, Python and TypeScript
  harnesses and Lean-compatibility helpers, `LirPython.lean` (a rules_lang
  renderer for Python), a mutation tester, and `.proto` schemas for vectors
  and mutation lists.
- Worked examples: a token bucket rate limiter (proven properties, rules_lang
  contract, Python and TypeScript ports) and a balls-into-bins experiment
  (preregistration, design, runners in both languages).
