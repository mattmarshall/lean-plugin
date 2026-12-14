# Changelog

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
