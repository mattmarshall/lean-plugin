"""Token bucket rate limiter, translated from `TokenBucket.Model` (Lean).

Each function names the Lean definition it translates. Behavior is checked by
`test_conformance.py`, which replays the vectors the Lean model printed; the
theorems in `TokenBucket.Spec` (capacity invariant, monotone clock, burst
bound) hold for this code only to the extent those vectors cover it.

`Config`, `State` and the decision strings come from `contract.py`, which
rules_lang emits from `TokenBucket/Contract.lean`; field names are Lean's JSON
keys, so they are camelCase here too.
"""

from __future__ import annotations

from dataclasses import replace
from typing import Iterable, List, Tuple

from contract import ALLOW, DENY, Config, State
from lean_compat import nat_sub

Decision = str  # ALLOW or DENY


def init(cfg: Config, now: int) -> State:
    """`TokenBucket.Config.init`"""
    return State(tokens=cfg.capacity, lastTick=now)


def refill(cfg: Config, s: State, now: int) -> State:
    """`TokenBucket.refill`. Elapsed time truncates at zero, as `Nat` subtraction does."""
    elapsed = nat_sub(now, s.lastTick)
    return State(
        tokens=min(cfg.capacity, s.tokens + cfg.refillPerTick * elapsed),
        lastTick=max(s.lastTick, now),
    )


def step(cfg: Config, s: State, now: int, cost: int) -> Tuple[Decision, State]:
    """`TokenBucket.step`"""
    s2 = refill(cfg, s, now)
    if cost <= s2.tokens:
        return ALLOW, replace(s2, tokens=s2.tokens - cost)
    return DENY, s2


def run(cfg: Config, s: State, reqs: Iterable[Tuple[int, int]]) -> Tuple[List[Decision], State]:
    """`TokenBucket.run`. The Lean recursion threads state left to right; so does this loop."""
    decisions = []
    for now, cost in reqs:
        d, s = step(cfg, s, now, cost)
        decisions.append(d)
    return decisions, s


def spent(cfg: Config, s: State, reqs: Iterable[Tuple[int, int]]) -> int:
    """`TokenBucket.spent`"""
    total = 0
    for now, cost in reqs:
        d, s = step(cfg, s, now, cost)
        if d == ALLOW:
            total += cost
    return total
