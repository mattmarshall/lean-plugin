# Conformance vectors

A vector file is JSON Lines. Each line is one `lean.conformance.v1.Vector`
(`assets/proto/vector.proto`):

```json
{"args":[{"capacity":3,"refillPerTick":1},{"lastTick":0,"tokens":2},4,1],"expected":["allow",{"lastTick":4,"tokens":3}],"fn":"step","name":"step/57"}
```

`fn` picks the port's adapter, `args` are the Lean function's arguments in
order, and `expected` is Lean's result.

## Writing `Vectors.lean`

```lean
import Conformance
import MyPkg.Model

namespace MyPkg.Vectors
open Lean Conformance

deriving instance ToJson for Config
deriving instance ToJson for State
deriving instance ToJson for Decision

def configs : List Config := Id.run do
  let mut out := []
  for capacity in [0, 1, 3, 5] do
    for refillPerTick in [0, 1, 2] do
      out := out ++ [{ capacity := capacity, refillPerTick := refillPerTick }]
  return out

def stepCases : List (List Json × Json) := Id.run do
  let mut out := []
  for cfg in configs do
    for s in states do
      for now in [0, 3, 4, 10] do
        for cost in [0, 1, 3, 6] do
          let (d, s') := step cfg s now cost
          out := out ++ [([toJson cfg, toJson s, toJson now, toJson cost], toJson (d, s'))]
  return out

end MyPkg.Vectors

open MyPkg.Vectors Conformance in
def main : IO Unit :=
  emit (family "step" stepCases ++ family "run" runCases)
```

- Build grids with `Id.run do` and nested `for` loops (core Lean has no
  `List` monad). Write structure literals with explicit fields
  (`{ capacity := capacity }`); the shorthand `{ capacity }` can parse as a
  set.
- `family fn cases` names vectors `fn/0`, `fn/1`, and so on.
- Keep `deriving instance ToJson` in `Vectors.lean`, so the model stays free
  of serialization.
- Emit `UInt64` values with `toJson x.toNat` (plain `toJson` writes a string)
  and floats with `f64 x`.

## What to cover

| Kind | Example |
|---|---|
| Zero and empty | capacity 0, no requests, `n = 0` bins |
| Boundaries | cost equal to the tokens available; the last valid index |
| Lean-specific semantics | `now` earlier than `lastTick` (truncating subtraction); negative operands of `/` and `%`; values above 2^53 and near 2^64 |
| The theorems' territory | sequences long enough that the invariant and the bound matter |
| Composition | the top-level function over many steps, not only the helpers |
| Pseudo-random bulk | a few hundred cases from `SplitMix64` with a fixed seed |

A pseudo-random family must be deterministic: draw from
`Conformance.SplitMix64` with a seed written in the file, never from `IO.rand`.

Size: hundreds to a few thousand vectors runs in well under a second in both
harnesses. A file over a few megabytes slows reviews; thin the grid before
adding more random cases.

## Running a port against them

Python:

```python
from conformance import check_vectors

ADAPTERS = {
    "step": lambda a: encode_step(step(config(a[0]), state(a[1]), nat(a[2]), nat(a[3]))),
}
checked = check_vectors(VECTORS, ADAPTERS)  # raises AssertionError listing mismatches
```

TypeScript:

```ts
import { checkVectors } from "./conformance.ts";
const checked = checkVectors(vectors, adapters); // throws listing mismatches
```

Both return the number of vectors checked per `fn`, fail when the file is
empty or when a `fn` has no adapter, and report the first ten mismatches with
their arguments, expected and actual values. Comparison is structural: `1`
and `1.0` differ, `true` and `1` differ, floats compare by bits.

## When a vector fails

1. Read the failing vector's `args`; rerun the Lean definition on them with
   `#eval` to confirm the expected value.
2. Check the semantics table in `type-mapping.md`: most failures are
   truncating subtraction, Euclidean division, an out-of-range index, or a
   tie-break.
3. Fix the port, not the vectors. Change the vectors only when the Lean model
   changed, and regenerate them from Lean.
