/**
 * Replay the Lean model's vectors against `tokenBucket.ts`.
 *
 *     node --test conformance.test.ts
 *
 * Bazel sets CONFORMANCE_VECTORS to the file Lean just emitted.
 */
import assert from "node:assert/strict";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { type Adapter, checkVectors, type Json } from "./conformance.ts";
import { requireNat } from "./leanCompat.ts";
import { type Config, refill, run, spent, type State, step } from "./tokenBucket.ts";

const here = dirname(fileURLToPath(import.meta.url));
const vectors = process.env.CONFORMANCE_VECTORS ?? join(here, "..", "vectors", "token_bucket.jsonl");

type Obj = { [key: string]: Json };
const nat = (j: Json): bigint => requireNat(j as bigint);

// Codecs between Lean's derived JSON and the TypeScript types.
const config = (j: Json): Config => ({
  capacity: nat((j as Obj).capacity),
  refillPerTick: nat((j as Obj).refillPerTick),
});
const state = (j: Json): State => ({ tokens: nat((j as Obj).tokens), lastTick: nat((j as Obj).lastTick) });
const stateJson = (s: State): Json => ({ tokens: s.tokens, lastTick: s.lastTick });
const reqs = (j: Json): [bigint, bigint][] => (j as Json[][]).map(([now, cost]) => [nat(now), nat(cost)]);

const adapters: Record<string, Adapter> = {
  refill: ([cfg, s, now]) => stateJson(refill(config(cfg), state(s), nat(now))),
  step: ([cfg, s, now, cost]) => {
    const [d, s2] = step(config(cfg), state(s), nat(now), nat(cost));
    return [d, stateJson(s2)];
  },
  run: ([cfg, s, rs]) => {
    const [ds, s2] = run(config(cfg), state(s), reqs(rs));
    return [ds, stateJson(s2)];
  },
  spent: ([cfg, s, rs]) => spent(config(cfg), state(s), reqs(rs)),
};

test("translation reproduces every Lean vector", () => {
  const checked = checkVectors(vectors, adapters);
  for (const fn of Object.keys(adapters)) assert.ok((checked.get(fn) ?? 0) > 0, fn);
});
