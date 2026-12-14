"""Balls into bins, translated from `BallsIntoBins.Model` (Lean).

Draw order and tie-breaking are part of the procedure; `test_conformance.py`
checks this port against Lean trial by trial before `run_experiment.py` uses it
at sizes Lean is not asked to compute.
"""

from __future__ import annotations

from typing import List, Sequence, Tuple

from splitmix64 import SplitMix64


def sample(n: int, k: int, g: SplitMix64) -> Tuple[List[int], SplitMix64]:
    """`BallsIntoBins.sample`: `k` indices in [0, n), first draw first."""
    out = []
    for _ in range(k):
        c, g = g.below(n)
        out.append(c)
    return out, g


def _get(loads: Sequence[int], i: int) -> int:
    """`Array.getD i 0`"""
    return loads[i] if 0 <= i < len(loads) else 0


def least_loaded(loads: Sequence[int], choices: Sequence[int]) -> int:
    """`BallsIntoBins.leastLoaded`: the earliest of the least loaded; 0 if none."""
    if not choices:
        return 0
    best = choices[0]
    for i in choices[1:]:
        if _get(loads, i) < _get(loads, best):
            best = i
    return best


def throw_ball(n: int, d: int, loads: Sequence[int], g: SplitMix64) -> Tuple[List[int], SplitMix64]:
    """`BallsIntoBins.throwBall`. Returns a new list, as Lean's `Array.modify` does."""
    choices, g = sample(n, d, g)
    out = list(loads)
    i = least_loaded(out, choices)
    if i < len(out):  # `Array.modify` ignores an index out of range
        out[i] += 1
    return out, g


def throw_many(n: int, d: int, k: int, loads: Sequence[int], g: SplitMix64) -> List[int]:
    """`BallsIntoBins.throwMany`, mutating one private copy instead of copying per ball."""
    out = list(loads)
    for _ in range(k):
        choices, g = sample(n, d, g)
        i = least_loaded(out, choices)
        if i < len(out):
            out[i] += 1
    return out


def trial(n: int, m: int, d: int, seed: int) -> List[int]:
    """`BallsIntoBins.trial`"""
    return throw_many(n, d, m, [0] * n, SplitMix64(seed))


def max_load(loads: Sequence[int]) -> int:
    """`BallsIntoBins.maxLoad`"""
    return max(loads, default=0)


def trial_seeds(seed: int, k: int) -> List[int]:
    """`BallsIntoBins.trialSeeds`"""
    return SplitMix64(seed).take(k)
