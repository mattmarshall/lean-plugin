/**
 * Balls into bins, translated from `BallsIntoBins.Model` (Lean).
 *
 * Lean's `Nat` crosses the boundary as `bigint` (see `adapters.ts`). Inside the
 * port, bin indices and loads are `number`: an index is below `n`, a load is at
 * most `m`, and callers keep both under 2^53 (`adapters.ts` checks).
 * Draw order and tie-breaking are part of the procedure.
 */
import { SplitMix64 } from "./splitmix64.ts";

/** `BallsIntoBins.sample`: `k` indices in [0, n), first draw first. */
export function sample(n: number, k: number, g: SplitMix64): [number[], SplitMix64] {
  const out: number[] = [];
  const bound = BigInt(n);
  for (let i = 0; i < k; i++) {
    const [c, next] = g.below(bound);
    out.push(Number(c));
    g = next;
  }
  return [out, g];
}

/** `Array.getD i 0` */
const getD = (loads: readonly number[], i: number): number => (i < loads.length ? loads[i] : 0);

/** `BallsIntoBins.leastLoaded`: the earliest of the least loaded; 0 if none. */
export function leastLoaded(loads: readonly number[], choices: readonly number[]): number {
  if (choices.length === 0) return 0;
  let best = choices[0];
  for (const i of choices.slice(1)) if (getD(loads, i) < getD(loads, best)) best = i;
  return best;
}

/** `BallsIntoBins.throwBall`. Returns a new array, as Lean's `Array.modify` does. */
export function throwBall(n: number, d: number, loads: readonly number[], g: SplitMix64): [number[], SplitMix64] {
  const [choices, next] = sample(n, d, g);
  const out = [...loads];
  const i = leastLoaded(out, choices);
  if (i < out.length) out[i] += 1; // `Array.modify` ignores an index out of range
  return [out, next];
}

/** `BallsIntoBins.throwMany`, mutating one private copy instead of copying per ball. */
export function throwMany(n: number, d: number, k: number, loads: readonly number[], g: SplitMix64): number[] {
  const out = [...loads];
  for (let b = 0; b < k; b++) {
    const [choices, next] = sample(n, d, g);
    g = next;
    const i = leastLoaded(out, choices);
    if (i < out.length) out[i] += 1;
  }
  return out;
}

/** `BallsIntoBins.trial` */
export function trial(n: number, m: number, d: number, seed: bigint): number[] {
  return throwMany(n, d, m, new Array<number>(n).fill(0), new SplitMix64(seed));
}

/** `BallsIntoBins.maxLoad` */
export function maxLoad(loads: readonly number[]): number {
  return loads.reduce((a, b) => Math.max(a, b), 0);
}

/** `BallsIntoBins.trialSeeds` */
export function trialSeeds(seed: bigint, k: number): bigint[] {
  return new SplitMix64(seed).take(k);
}
