"""Replay the Lean procedure's vectors against `balls_into_bins.py`."""

from __future__ import annotations

import os
import unittest

from balls_into_bins import least_loaded, throw_ball, trial, trial_seeds
from conformance import check_vectors
from splitmix64 import SplitMix64

HERE = os.path.dirname(os.path.abspath(__file__))
VECTORS = os.environ.get(
    "CONFORMANCE_VECTORS", os.path.join(HERE, "..", "vectors", "balls_into_bins.jsonl")
)


def adapt_take(a):
    seed, k = a
    return SplitMix64(seed).take(k)


def adapt_throw_ball(a):
    n, d, loads, seed = a
    out, g = throw_ball(n, d, loads, SplitMix64(seed))
    return [out, g.state]


def adapt_least_loaded(a):
    loads, choices = a
    return least_loaded(loads, choices)


def adapt_trial(a):
    n, m, d, seed = a
    return trial(n, m, d, seed)


def adapt_trial_seeds(a):
    seed, k = a
    return trial_seeds(seed, k)


ADAPTERS = {
    "leastLoaded": adapt_least_loaded,
    "take": adapt_take,
    "throwBall": adapt_throw_ball,
    "trial": adapt_trial,
    "trialSeeds": adapt_trial_seeds,
}


class ConformanceTest(unittest.TestCase):
    def test_vectors(self):
        checked = check_vectors(VECTORS, ADAPTERS)
        for fn in ADAPTERS:
            self.assertGreater(checked[fn], 0, fn)


if __name__ == "__main__":
    unittest.main()
