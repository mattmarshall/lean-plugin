/**
 * Adapters from Lean's vector arguments to the TypeScript port. Shared by
 * `conformance.test.ts` and `runExperiment.ts`, which refuses to run until
 * every vector passes.
 */
import type { Adapter, Json } from "./conformance.ts";
import { requireNat } from "./leanCompat.ts";
import { leastLoaded, throwBall, trial, trialSeeds } from "./ballsIntoBins.ts";
import { SplitMix64 } from "./splitmix64.ts";

/** A Lean `Nat` the port holds as a `number`: reject anything beyond 2^53. */
export function small(j: Json, what = "value"): number {
  const v = requireNat(j as bigint, what);
  if (v > BigInt(Number.MAX_SAFE_INTEGER)) throw new RangeError(`${what} ${v} does not fit a JS number`);
  return Number(v);
}

const seed = (j: Json): bigint => requireNat(j as bigint, "seed");
const nats = (xs: number[]): bigint[] => xs.map(BigInt);

export const adapters: Record<string, Adapter> = {
  leastLoaded: ([loads, choices]) =>
    BigInt(leastLoaded((loads as Json[]).map((x) => small(x, "load")), (choices as Json[]).map((x) => small(x, "choice")))),
  take: ([s, k]) => new SplitMix64(seed(s)).take(small(k, "k")),
  throwBall: ([n, d, loads, s]) => {
    const [out, g] = throwBall(small(n, "n"), small(d, "d"), (loads as Json[]).map((x) => small(x, "load")), new SplitMix64(seed(s)));
    return [nats(out), g.state];
  },
  trial: ([n, m, d, s]) => nats(trial(small(n, "n"), small(m, "m"), small(d, "d"), seed(s))),
  trialSeeds: ([s, k]) => trialSeeds(seed(s), small(k, "k")),
};
