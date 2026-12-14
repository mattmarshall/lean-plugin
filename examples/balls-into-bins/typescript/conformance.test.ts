/**
 * Replay the Lean procedure's vectors against `ballsIntoBins.ts`.
 *
 *     node --test conformance.test.ts
 *
 * Bazel sets CONFORMANCE_VECTORS to the file Lean just emitted.
 */
import assert from "node:assert/strict";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { adapters } from "./adapters.ts";
import { checkVectors } from "./conformance.ts";

const here = dirname(fileURLToPath(import.meta.url));
const vectors = process.env.CONFORMANCE_VECTORS ?? join(here, "..", "vectors", "balls_into_bins.jsonl");

test("translation reproduces every Lean vector", () => {
  const checked = checkVectors(vectors, adapters);
  for (const fn of Object.keys(adapters)) assert.ok((checked.get(fn) ?? 0) > 0, fn);
});
