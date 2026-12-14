# Changelog

## 0.2.0 (2026-12-14)

Requires rules_lang 0.7.0 for `aion_emit` contracts.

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
