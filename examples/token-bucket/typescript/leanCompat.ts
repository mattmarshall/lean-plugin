/**
 * Lean 4 semantics for TypeScript translations.
 *
 * Every Lean integer type (`Nat`, `Int`, `UIntN`, `Fin n`) maps to `bigint`:
 * `number` silently loses integers above 2^53, and `/` on `number` produces
 * fractions. Each helper names the Lean expression it reproduces. Checked
 * against Lean v4.30.0-rc2 and v4.32.2.
 *
 * Erasable syntax only, so Node >= 22.18 runs it directly (`node file.ts`).
 */

/** Reject a negative value where Lean has a `Nat`. */
export function requireNat(value: bigint, what = "value"): bigint {
  if (typeof value !== "bigint" || value < 0n) {
    throw new RangeError(`${what} must be a natural number, got ${String(value)}`);
  }
  return value;
}

/** `a - b` on `Nat`: truncates at zero (`3 - 5 = 0`). */
export function natSub(a: bigint, b: bigint): bigint {
  return a >= b ? a - b : 0n;
}

/** `a / b` on `Nat`: `a / 0 = 0` (bigint division would throw). */
export function natDiv(a: bigint, b: bigint): bigint {
  return b === 0n ? 0n : a / b;
}

/** `a % b` on `Nat`: `a % 0 = a`. */
export function natMod(a: bigint, b: bigint): bigint {
  return b === 0n ? a : a % b;
}

function abs(x: bigint): bigint {
  return x < 0n ? -x : x;
}

/** `a % b` on `Int`: Euclidean, never negative (`-7 % 2 = 1`); `a % 0 = a`. */
export function intEmod(a: bigint, b: bigint): bigint {
  if (b === 0n) return a;
  const m = a % abs(b); // bigint `%` takes the dividend's sign
  return m < 0n ? m + abs(b) : m;
}

/** `a / b` on `Int`: Euclidean (`-7 / 2 = -4`, `7 / -2 = -3`); `a / 0 = 0`.
 *  Bigint `/` truncates toward zero instead, so `-7n / 2n === -3n`. */
export function intEdiv(a: bigint, b: bigint): bigint {
  if (b === 0n) return 0n;
  return (a - intEmod(a, b)) / b; // exact division
}

/** `Int.tdiv a b`: rounds toward zero, which is bigint `/`; `a` tdiv `0` = `0`. */
export function intTdiv(a: bigint, b: bigint): bigint {
  return b === 0n ? 0n : a / b;
}

/** Wrap to `UInt64`. */
export function u64(x: bigint): bigint {
  return BigInt.asUintN(64, x);
}

/** Wrap to `UInt8`/`UInt16`/`UInt32`/`UInt64` by bit width. */
export function uint(bits: number, x: bigint): bigint {
  return BigInt.asUintN(bits, x);
}

/** `Float.round`: half away from zero. `Math.round(-2.5)` is `-2`; Lean gives `-3`. */
export function floatRound(x: number): number {
  if (!Number.isFinite(x)) return x;
  const f = Math.floor(Math.abs(x));
  const r = Math.abs(x) - f >= 0.5 ? f + 1 : f;
  return x < 0 || Object.is(x, -0) ? -r : r;
}

/** `Float.toUInt64`: saturates; negative and NaN give 0. */
export function floatToUInt64(x: number): bigint {
  if (Number.isNaN(x) || x <= 0) return 0n;
  if (x >= 2 ** 64) return (1n << 64n) - 1n;
  return BigInt(Math.trunc(x));
}

/** Decode the exact double that Lean's `Float.toBits` produced. */
export function f64FromBits(bits: bigint): number {
  const view = new DataView(new ArrayBuffer(8));
  view.setBigUint64(0, bits);
  return view.getFloat64(0);
}

/** Lean's `Float.toBits`. */
export function f64ToBits(x: number): bigint {
  const view = new DataView(new ArrayBuffer(8));
  view.setFloat64(0, x);
  return view.getBigUint64(0);
}

/** `String.length`: Unicode scalar values. `"😀".length` is 2 in JavaScript, 1 in Lean. */
export function strLength(s: string): bigint {
  return BigInt([...s].length);
}

/** `String` order (`<`): by code point. JavaScript `<` compares UTF-16 code units,
 *  which disagrees for characters outside the Basic Multilingual Plane. */
export function strCompare(a: string, b: string): -1 | 0 | 1 {
  const x = [...a];
  const y = [...b];
  for (let i = 0; i < Math.min(x.length, y.length); i++) {
    const cx = x[i].codePointAt(0)!;
    const cy = y[i].codePointAt(0)!;
    if (cx !== cy) return cx < cy ? -1 : 1;
  }
  return x.length === y.length ? 0 : x.length < y.length ? -1 : 1;
}
