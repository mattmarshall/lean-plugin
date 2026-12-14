/**
 * Token bucket rate limiter, translated from `TokenBucket.Model` (Lean).
 *
 * Lean `Nat` is `bigint` here. `Config`, `State` and the decision strings
 * come from `contract.ts`, which rules_lang emits from `TokenBucket/Contract.lean`. Each function names the Lean definition it
 * translates; `conformance.test.ts` replays the vectors the Lean model printed.
 */
import { ALLOW, type Config, DENY, type State } from "./contract.ts";
import { natSub } from "./leanCompat.ts";

export type { Config, State };

/** `TokenBucket.Decision`, spelled as Lean's JSON writes it (from `contract.ts`). */
export type Decision = typeof ALLOW | typeof DENY;

const min = (a: bigint, b: bigint): bigint => (a < b ? a : b);
const max = (a: bigint, b: bigint): bigint => (a > b ? a : b);

/** `TokenBucket.Config.init` */
export function init(cfg: Config, now: bigint): State {
  return { tokens: cfg.capacity, lastTick: now };
}

/** `TokenBucket.refill`. Elapsed time truncates at zero, as `Nat` subtraction does. */
export function refill(cfg: Config, s: State, now: bigint): State {
  const elapsed = natSub(now, s.lastTick);
  return {
    tokens: min(cfg.capacity, s.tokens + cfg.refillPerTick * elapsed),
    lastTick: max(s.lastTick, now),
  };
}

/** `TokenBucket.step` */
export function step(cfg: Config, s: State, now: bigint, cost: bigint): [Decision, State] {
  const s2 = refill(cfg, s, now);
  if (cost <= s2.tokens) return [ALLOW, { ...s2, tokens: s2.tokens - cost }];
  return [DENY, s2];
}

/** `TokenBucket.run` */
export function run(
  cfg: Config,
  s: State,
  reqs: ReadonlyArray<readonly [bigint, bigint]>,
): [Decision[], State] {
  const decisions: Decision[] = [];
  let state = s;
  for (const [now, cost] of reqs) {
    const [d, next] = step(cfg, state, now, cost);
    decisions.push(d);
    state = next;
  }
  return [decisions, state];
}

/** `TokenBucket.spent` */
export function spent(cfg: Config, s: State, reqs: ReadonlyArray<readonly [bigint, bigint]>): bigint {
  let total = 0n;
  let state = s;
  for (const [now, cost] of reqs) {
    const [d, next] = step(cfg, state, now, cost);
    if (d === ALLOW) total += cost;
    state = next;
  }
  return total;
}
