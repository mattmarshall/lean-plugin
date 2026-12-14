# Python ports

## Conventions

- Python 3.9 or later, standard library only. No `match` statements (3.10+).
  Use `from __future__ import annotations` and `typing` generics
  (`List[int]`, `Tuple[...]`, `Optional[...]`) so annotations work on 3.9.
- One module per Lean namespace (`token_bucket.py` for `TokenBucket`). Each
  function's docstring names the Lean definition: ``"""`TokenBucket.step`"""``.
- Lean structures become `@dataclass(frozen=True)` with Lean's field names,
  which are also the JSON keys. When rules_lang emits a `contract.py`
  (`rules-lang.md`), import the dataclasses from it instead of declaring them.
- Lean's nullary inductives become string constants with the JSON spelling
  (`ALLOW = "allow"`), or a `str`-valued `Enum` when you need a closed type.
- Pure functions return new values. Mutating a private copy inside a loop is
  fine when it cannot be observed (see `throw_many` in balls-into-bins).
- Use `lean_compat` wherever the arithmetic differs from Python's
  (`nat_sub`, `int_ediv`, `int_emod`, `nat_div`, `nat_mod`, `u64`, `uint`,
  `float_round`, `float_to_uint64`). Check inputs that must be `Nat` at the
  boundary with `require_nat`.
- Randomness only from `splitmix64.SplitMix64`, in the order Lean draws.

## The conformance test

```python
"""Replay the Lean model's vectors against `token_bucket.py`."""

from __future__ import annotations

import os
import unittest

from conformance import check_vectors
from contract import ALLOW, DENY, Config, State
from lean_compat import require_nat
from token_bucket import refill, run, spent, step

HERE = os.path.dirname(os.path.abspath(__file__))
VECTORS = os.environ.get(
    "CONFORMANCE_VECTORS", os.path.join(HERE, "..", "vectors", "token_bucket.jsonl")
)


def nats(j) -> dict:
    return {k: require_nat(v) for k, v in j.items()}


def config(j) -> Config:
    return Config(**nats(j))


def state(j) -> State:
    return State(**nats(j))


def adapt_step(a):
    d, s = step(config(a[0]), state(a[1]), require_nat(a[2]), require_nat(a[3]))
    return [d, vars(s)]


ADAPTERS = {"step": adapt_step}  # one entry per `fn` in the file


class ConformanceTest(unittest.TestCase):
    def test_vectors(self):
        checked = check_vectors(VECTORS, ADAPTERS)
        for fn in ADAPTERS:
            self.assertGreater(checked[fn], 0, fn)


if __name__ == "__main__":
    unittest.main()
```

Run it with `python3 test_conformance.py` (or `python3 -m unittest`) from the
port's directory.

## An experiment runner

`run_experiment.py` in the `outline-experiment` skill's
`examples/balls-into-bins/python/` is the pattern:

1. `check_vectors(VECTORS, ADAPTERS)` first; import `ADAPTERS` from the test
   module so the runner and the test cannot drift apart.
2. `json.load` the design Lean printed (`EXPERIMENT_DESIGN`, defaulting to the
   committed `design.json`).
3. Run every cell, summarize with `statistics.fmean` and `statistics.stdev`,
   and apply the decision rule from the Lean preregistration.
4. Print a Markdown table; `--out` writes the results JSON; `--check` compares
   a rerun with the committed results, exact for integers, means and
   verdicts, within `1e-9` for standard deviations and interval ends.

`statistics.stdev` rounds its last bit differently in Python 3.9 and 3.12
(3.12 rounds once from exact arithmetic), so record results with the Python
that CI runs, and never compare derived floats exactly across versions.

## Bazel

```python
load("@rules_python//python:py_test.bzl", "py_test")

py_test(
    name = "conformance_test",
    srcs = ["conformance.py", "contract.py", "lean_compat.py", "test_conformance.py", "token_bucket.py"],
    data = ["//pkg/lean:vectors_emit"],  # the file Lean just emitted, not the committed copy
    env = {"CONFORMANCE_VECTORS": "$(rootpath //pkg/lean:vectors_emit)"},
    imports = ["."],
    main = "test_conformance.py",
)
```

`vectors_emit` is the `lean_emit` that `lean_regen_test(name = "vectors", ...)`
creates. A runner check is a `py_test` with `main = "run_experiment.py"` and
`args = ["--check", "$(rootpath //pkg/results:results.json)"]`.
