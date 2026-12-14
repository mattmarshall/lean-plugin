# Lean semantics a port must reproduce

Values below were printed by Lean 4.30 (`#eval`), Python 3 and Node. The
helpers named are in `assets/python/lean_compat.py` and
`assets/typescript/leanCompat.ts`.

## Integers

| Expression | Lean | Python | JavaScript (`bigint`) | Helper |
|---|---|---|---|---|
| `(3 - 5 : Nat)` | `0` | `-2` | `-2n` | `nat_sub` / `natSub` |
| `(-7 : Int) / 2` | `-4` | `-4` (`//`) | `-3n` | `int_ediv` / `intEdiv` |
| `(7 : Int) / -2` | `-3` | `-4` | `-3n` | `int_ediv` / `intEdiv` |
| `(-7 : Int) / -2` | `4` | `3` | `3n` | `int_ediv` / `intEdiv` |
| `(-7 : Int) % 2` | `1` | `1` | `-1n` | `int_emod` / `intEmod` |
| `(7 : Int) % -2` | `1` | `-1` | `1n` | `int_emod` / `intEmod` |
| `(7 : Nat) / 0` | `0` | raises | throws | `nat_div` / `natDiv` |
| `(7 : Nat) % 0` | `7` | raises | throws | `nat_mod` / `natMod` |
| `(-7 : Int) % 0` | `-7` | raises | throws | `int_emod` / `intEmod` |
| `(255 : UInt8) + 1` | `0` | `256` | `256n` | `uint(8, x)` / `uint(8, x)` |
| `(0 : UInt64) - 1` | `18446744073709551615` | `-1` | `-1n` | `u64` / `u64` |
| `toJson (2^70 : Nat)` | `1180591620717411303424` | exact | exact only as `bigint` | `parseJson` |

`Int.tdiv` and `Int.tmod` (truncating) exist in Lean too; use `int_tdiv` /
`intTdiv` when the model calls them.

## Floats

| Expression | Lean | Note |
|---|---|---|
| `toString (0.1 + 0.2 : Float)` | `"0.300000"` | six decimals, always |
| `toJson (0.1 + 0.2 : Float)` | `0.3` | lossy: never compare floats through JSON text |
| `(2.5 : Float).round` | `3.0` | half away from zero; Python's `round(2.5)` is `2` |
| `(-2.5 : Float).round` | `-3.0` | `float_round` / `floatRound` |
| `(-3.7 : Float).toUInt64` | `0` | saturates; `float_to_uint64` / `floatToUInt64` |
| `(1e30 : Float).toUInt64` | `18446744073709551615` | saturates at the top too |

Encode every float in vectors with `Conformance.f64` (its 64-bit pattern) and
compare bit for bit. The harnesses decode `{"f64": "..."}` automatically and
treat two NaNs with the same bits as equal.

Proofs about `Float` are rarely possible: Lean treats it as opaque. If the
problem is about real numbers, model it with `Rat` or `Int` (scaled) and
translate that; keep `Float` for problems that are about floating point.

## Strings

| Expression | Lean | JavaScript |
|---|---|---|
| `"héllo😀".length` | `6` (Unicode scalar values) | `7` (UTF-16 units); use `strLength` |
| `"Z" < "a"` | `true` (code points) | `true` |
| `"😀" < "￿"` | `false` (code points) | `true` (UTF-16 units); use `strCompare` |

Python's `len` and `<` on `str` match Lean.

## Containers

| Expression | Lean | Python / JavaScript |
|---|---|---|
| `#[1,2,3].modify 7 (· + 1)` | `#[1, 2, 3]` (out of range: unchanged) | `IndexError` / silently writes a hole |
| `#[1,2,3].getD 9 0` | `0` | `IndexError` / `undefined` |
| `#[1,2,3].set! 7 0` | `#[1, 2, 3]` plus a panic message | — |
| `xs[i]!` out of range | default value plus a panic message | raises / `undefined` |
| `List.mergeSort` | stable | `sorted` and `Array.prototype.sort` are stable |
| `Std.HashMap.toList` | unspecified order | sort before emitting |

## JSON produced by `deriving ToJson`

| Lean value | JSON |
|---|---|
| `structure Config where capacity : Nat; refillPerTick : Nat` | `{"capacity": 3, "refillPerTick": 1}` (keys sorted on output) |
| `inductive Decision \| allow \| deny` | `"allow"` |
| `inductive Shape \| rect (w h : Nat) \| circle (r : Nat)` | `{"rect": {"h": 4, "w": 3}}` |
| `(a, b)` | `[a, b]` |
| `none`, `some x` | `null`, `x` |
| `(5 : UInt64)` | `"5"`, a string. Emit `toJson x.toNat` to get the number `5`, as the examples do |

Name constructor arguments; unnamed ones encode as positional arrays that are
easy to misread.
