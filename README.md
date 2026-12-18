# lean-plugin

A Claude Code plugin marketplace with one plugin, **lean**: outline problems
and experiments in Lean 4, prove what matters, and translate the result into
Python and TypeScript programs that are checked against Lean.

```
/plugin marketplace add mattmarshall/lean-plugin
/plugin install lean@lean-plugin
```

What the plugin adds, and what you need installed, is in
[plugins/lean/README.md](plugins/lean/README.md). Installed copies do not
update on their own unless you turn on auto-update; see
[Updating](plugins/lean/README.md#updating).

## Why

Lean is good at saying exactly what a program should do and proving it. Most
programs still have to run in Python or TypeScript. The plugin connects the
two without pretending a port inherits Lean's proofs:

- Lean runs the outline and prints **conformance vectors**: inputs with Lean's
  exact outputs, chosen to hit the edges ports get wrong (`Nat` subtraction,
  Euclidean division, out-of-range indices, ties, big integers).
- Each port must reproduce every vector, and a **mutation test** proves the
  vectors can catch realistic bugs.
- Names, constants and record shapes are written once in Lean and emitted with
  [rules_lang](https://registry.tbzl.dev/) (`gnomon_emit`) as TypeScript and
  Python.
- Experiments are **preregistered** in Lean (design, hypothesis, decision
  rule); runners read the design Lean printed and check themselves against
  Lean before running at full scale.
- Every claim carries its level: proven, checked, sampled or stated.

## Repository layout

| Path | Contents |
|---|---|
| `.claude-plugin/marketplace.json` | The marketplace listing |
| `plugins/lean/` | The plugin: skills, agent, hook, language server config |
| `examples/token-bucket/` | A rate limiter: Lean model with four proven properties, a rules_lang contract, Python and TypeScript ports |
| `examples/balls-into-bins/` | An experiment: does choosing the less loaded of two bins lower the maximum load? Lean preregistration and design, runners in both languages, recorded results |
| `tools/lake/`, `tools/node/` | Lean toolchain workspace and Node wrappers for Bazel |
| `tools/icon/icon.svg` | Source of the plugin icon |
| `tools/release/` | CI's version and CHANGELOG check, and the release job's script |

The plugin's bundled examples and assets are copies of files Bazel tests here;
`//:assets_in_sync_test` keeps them identical.

## Development

Bazel 9 (through Bazelisk) builds and tests everything. Lean targets need
macOS arm64 or Linux x86_64, the platforms rules_lang's prebuilt atlas
supports.

```sh
bazel test //...
python3 plugins/lean/hooks/proof_guard.py $(git ls-files '*.lean')
claude plugin validate --strict --profile directory plugins/lean
claude plugin validate --strict .claude-plugin/marketplace.json
```

The examples also build with Lake and run with plain Python 3.9+ and Node
22.18+, which CI checks too:

```sh
cd examples/token-bucket/lean && lake build && lake exe vectors | cmp - ../vectors/token_bucket.jsonl
cd ../python && python3 test_conformance.py
cd ../typescript && node --test conformance.test.ts
```

## License

MIT
