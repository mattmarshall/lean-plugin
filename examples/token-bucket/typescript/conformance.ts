/**
 * Replay Lean conformance vectors against a TypeScript translation.
 *
 * A vector file is JSON Lines; each line is one `lean.conformance.v1.Vector`
 * (`name`, `fn`, `args`, `expected`) printed by a Lean `main` that uses
 * `Conformance.Vector`. Integer literals are parsed to `bigint` from their
 * source text, so values above 2^53 arrive exactly; `{"f64": "<bits>"}` becomes
 * the exact double. A test supplies one adapter per Lean function:
 *
 *     const adapters = {
 *       step: ([cfg, s, now, cost]) => { const [d, s2] = step(config(cfg), …); return [d, stateJson(s2)]; },
 *     };
 *     checkVectors(path, adapters);
 *
 * `checkVectors` throws when a vector mismatches, when a function in the file
 * has no adapter, or when the file is empty.
 *
 * Node >= 22.18 (JSON.parse source access and type stripping). No npm packages.
 */
import { readFileSync } from "node:fs";
import { f64FromBits, f64ToBits } from "./leanCompat.ts";

export type Json = null | boolean | bigint | number | string | Json[] | { [key: string]: Json };
export type Adapter = (args: Json[]) => Json;

export interface Vector {
  name: string;
  fn: string;
  args: Json[];
  expected: Json;
}

const INTEGER = /^-?\d+$/;

/** JSON.parse, with every integer literal read as a bigint. */
export function parseJson(text: string): Json {
  return JSON.parse(text, (_key, value, context?: { source?: string }) =>
    typeof value === "number" && context?.source !== undefined && INTEGER.test(context.source)
      ? BigInt(context.source)
      : value,
  ) as Json;
}

export function loadVectors(path: string): Vector[] {
  const out: Vector[] = [];
  readFileSync(path, "utf8")
    .split("\n")
    .forEach((line, i) => {
      if (line.trim() === "") return;
      const v = parseJson(line) as unknown as Vector;
      for (const key of ["name", "fn", "args", "expected"]) {
        if (!(key in v)) throw new Error(`${path}:${i + 1}: vector is missing "${key}"`);
      }
      out.push(v);
    });
  return out;
}

/** Turn every `{"f64": "<bits>"}` into the exact number it encodes. */
export function decodeF64(value: Json): Json {
  if (Array.isArray(value)) return value.map(decodeF64);
  if (value !== null && typeof value === "object") {
    const keys = Object.keys(value);
    if (keys.length === 1 && keys[0] === "f64") return f64FromBits(BigInt(value.f64 as string));
    return Object.fromEntries(keys.map((k) => [k, decodeF64(value[k])]));
  }
  return value;
}

/** Structural equality. Integers must be bigints on both sides; floats compare
 *  bit for bit (so 0 and -0 differ) with any NaN equal to any NaN. */
export function same(expected: Json, actual: Json): boolean {
  if (typeof expected === "number" || typeof actual === "number") {
    if (typeof expected !== "number" || typeof actual !== "number") return false;
    if (Number.isNaN(expected) && Number.isNaN(actual)) return true;
    return f64ToBits(expected) === f64ToBits(actual);
  }
  if (Array.isArray(expected)) {
    return (
      Array.isArray(actual) &&
      expected.length === actual.length &&
      expected.every((e, i) => same(e, actual[i]))
    );
  }
  if (expected !== null && typeof expected === "object") {
    if (actual === null || typeof actual !== "object" || Array.isArray(actual)) return false;
    const ek = Object.keys(expected).sort();
    const ak = Object.keys(actual).sort();
    return ek.length === ak.length && ek.every((k, i) => k === ak[i] && same(expected[k], actual[k]));
  }
  return expected === actual;
}

export function show(value: Json): string {
  return JSON.stringify(value, (_k, v) => (typeof v === "bigint" ? v.toString() : v));
}

/** Replay every vector; throw listing the first mismatches. Returns counts per function. */
export function checkVectors(
  path: string,
  adapters: Record<string, Adapter>,
  maxReport = 10,
): Map<string, number> {
  const vectors = loadVectors(path);
  if (vectors.length === 0) throw new Error(`${path} holds no vectors`);
  const missing = [...new Set(vectors.map((v) => v.fn))].filter((fn) => !(fn in adapters)).sort();
  if (missing.length > 0) throw new Error(`no adapter for Lean function(s): ${missing.join(", ")}`);
  const checked = new Map<string, number>();
  const failures: string[] = [];
  for (const v of vectors) {
    const expected = decodeF64(v.expected);
    try {
      const actual = adapters[v.fn](decodeF64(v.args) as Json[]);
      if (!same(expected, actual)) {
        failures.push(
          `${v.name}:\n  args=${show(v.args)}\n  expected=${show(v.expected)}\n  actual=${show(actual)}`,
        );
      }
    } catch (err) {
      failures.push(`${v.name}: threw ${String(err)}\n  args=${show(v.args)}`);
    }
    checked.set(v.fn, (checked.get(v.fn) ?? 0) + 1);
  }
  if (failures.length > 0) {
    throw new Error(
      `${failures.length} of ${vectors.length} vectors failed\n${failures.slice(0, maxReport).join("\n")}`,
    );
  }
  return checked;
}
