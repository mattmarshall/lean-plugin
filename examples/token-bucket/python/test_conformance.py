"""Replay the Lean model's vectors against `token_bucket.py`.

Run from this directory with `python3 -m unittest`, or through Bazel
(`bazel test //examples/token-bucket/python:conformance_test`), which supplies
the vector file freshly emitted by Lean.
"""

from __future__ import annotations

import os
import unittest

from conformance import check_vectors
from lean_compat import require_nat
from contract import ALLOW, DENY, Config, State
from token_bucket import refill, run, spent, step

HERE = os.path.dirname(os.path.abspath(__file__))
VECTORS = os.environ.get(
    "CONFORMANCE_VECTORS", os.path.join(HERE, "..", "vectors", "token_bucket.jsonl")
)


# Codecs between Lean's derived JSON and the contract types. The contract's
# field names are Lean's JSON keys, so no renaming table is needed.
def nats(j) -> dict:
    return {k: require_nat(v) for k, v in j.items()}


def config(j) -> Config:
    return Config(**nats(j))


def state(j) -> State:
    return State(**nats(j))


def state_json(s: State):
    return vars(s)


def reqs(j):
    return [(require_nat(now), require_nat(cost)) for now, cost in j]


# Adapters: Lean JSON arguments -> translation -> Lean JSON result.
def adapt_refill(a):
    return state_json(refill(config(a[0]), state(a[1]), require_nat(a[2])))


def adapt_step(a):
    d, s = step(config(a[0]), state(a[1]), require_nat(a[2]), require_nat(a[3]))
    return [d, state_json(s)]


def adapt_run(a):
    ds, s = run(config(a[0]), state(a[1]), reqs(a[2]))
    return [ds, state_json(s)]


def adapt_spent(a):
    return spent(config(a[0]), state(a[1]), reqs(a[2]))


ADAPTERS = {"refill": adapt_refill, "step": adapt_step, "run": adapt_run, "spent": adapt_spent}


class ConformanceTest(unittest.TestCase):
    def test_vectors(self):
        checked = check_vectors(VECTORS, ADAPTERS)
        # Guard against an emitter change that quietly drops a family.
        for fn in ADAPTERS:
            self.assertGreater(checked[fn], 0, fn)

    def test_decision_strings_come_from_lean(self):
        # contract.py is emitted from Lean's own ToJson spelling.
        self.assertEqual((ALLOW, DENY), ("allow", "deny"))


if __name__ == "__main__":
    unittest.main()
