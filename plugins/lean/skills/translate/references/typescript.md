# TypeScript ports

## Runtime

The ports run directly under Node 22.18 or later, which strips types without
a build step (`node file.ts`, `node --test file.test.ts`). That allows only
erasable syntax:

- no `enum`, `namespace` with values, parameter properties, or `import =`;
- type-only imports marked `type` (`import { type Config } from "./contract.ts"`);
- imports with the `.ts` extension.

Type stripping does not type-check. Run `tsc --noEmit` (with
`allowImportingTsExtensions` and `erasableSyntaxOnly`) in projects that have
TypeScript installed; the conformance tests check behavior either way.

## Conventions

- Every Lean integer is a `bigint` at the boundary: `Nat`, `Int`, `UIntN`.
  `number` is a double and silently loses integers above 2^53. Narrow to
  `number` inside a port only where the value is provably small (an index
  below `n`, a count below `m`), and check it where it enters (`small()` in the `outline-experiment` skill's
  `examples/balls-into-bins/typescript/adapters.ts`).
- Use `leanCompat.ts` wherever arithmetic differs: `natSub`, `natDiv`,
  `natMod`, `intEdiv`, `intEmod`, `intTdiv`, `u64`, `uint`, `floatRound`,
  `floatToUInt64`, `strLength`, `strCompare`. `bigint` division truncates and
  throws `RangeError` on zero.
- Structures become `interface`s with `readonly` fields named as in Lean.
  Nullary inductives become string literal unions spelled as Lean's JSON
  (`"allow" | "deny"`), or `typeof ALLOW | typeof DENY` when the constants come
  from a generated `contract.ts`.
- Each function's doc comment names the Lean definition it translates.
- Randomness only from `splitmix64.ts`, in Lean's draw order.

## The conformance test

```ts
import assert from "node:assert/strict";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { type Adapter, checkVectors, type Json } from "./conformance.ts";
import { requireNat } from "./leanCompat.ts";
import { type Config, type State, step } from "./tokenBucket.ts";

const here = dirname(fileURLToPath(import.meta.url));
const vectors = process.env.CONFORMANCE_VECTORS ?? join(here, "..", "vectors", "token_bucket.jsonl");

type Obj = { [key: string]: Json };
const nat = (j: Json): bigint => requireNat(j as bigint);
const config = (j: Json): Config => ({ capacity: nat((j as Obj).capacity), refillPerTick: nat((j as Obj).refillPerTick) });
const state = (j: Json): State => ({ tokens: nat((j as Obj).tokens), lastTick: nat((j as Obj).lastTick) });

const adapters: Record<string, Adapter> = {
  step: ([cfg, s, now, cost]) => {
    const [d, s2] = step(config(cfg), state(s), nat(now), nat(cost));
    return [d, { tokens: s2.tokens, lastTick: s2.lastTick }];
  },
};

test("translation reproduces every Lean vector", () => {
  const checked = checkVectors(vectors, adapters);
  for (const fn of Object.keys(adapters)) assert.ok((checked.get(fn) ?? 0) > 0, fn);
});
```

`parseJson` in `conformance.ts` turns every integer literal into a `bigint`
from its source text (the `JSON.parse` reviver's `context.source`), so values
above 2^53 arrive intact. Adapters return `bigint`s for integers; returning a
`number` where Lean has an integer is a mismatch.

Run with `node --test conformance.test.ts`. An experiment runner is a plain
script (`node runExperiment.ts --check ../results/results.json`); keep its
adapters in a separate module (`adapters.ts`) so it can share them with the
test without registering tests.

## Bazel

rules_nodejs provides a hermetic Node; a tiny shell wrapper runs it:

```python
# MODULE.bazel
bazel_dep(name = "rules_nodejs", version = "6.7.7")
node = use_extension("@rules_nodejs//nodejs:extensions.bzl", "node")
node.toolchain(node_version = "24.22.1")
use_repo(node, "nodejs")
```

```sh
#!/usr/bin/env bash
# tools/node/node_test.sh: node_test.sh <node> <test files>...
set -euo pipefail
node="$1"; shift
exec "$node" --test "$@"
```

```python
load("@rules_shell//shell:sh_test.bzl", "sh_test")

sh_test(
    name = "conformance_test",
    srcs = ["//tools/node:node_test.sh"],
    args = ["$(rootpath @nodejs//:node_bin)", "$(rootpath conformance.test.ts)"],
    data = [
        "conformance.test.ts", "conformance.ts", "contract.ts", "leanCompat.ts", "tokenBucket.ts",
        "//pkg/lean:vectors_emit",
        "@nodejs//:node_bin",
    ],
    env = {"CONFORMANCE_VECTORS": "$(rootpath //pkg/lean:vectors_emit)"},
)
```
