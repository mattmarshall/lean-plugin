"""Replay Lean conformance vectors against a Python translation.

A vector file is JSON Lines; each line is one `lean.conformance.v1.Vector`
(`name`, `fn`, `args`, `expected`) printed by a Lean `main` that uses
`Conformance.Vector`. A test supplies one adapter per Lean function:

    def adapt_step(args):
        cfg, state, now, cost = args
        decision, s = step(decode_config(cfg), decode_state(state), now, cost)
        return [decision.value, encode_state(s)]

    check_vectors(path, {"step": adapt_step, ...})

The adapter decodes Lean's JSON arguments, calls the translation and encodes
the result back into Lean's JSON shape. `check_vectors` fails when a vector
mismatches, when a function in the file has no adapter, or when the file is
empty, so a renamed function cannot silently skip its cases.

Python 3.9+ and the standard library only.
"""

from __future__ import annotations

import json
import math
from collections import Counter
from typing import Any, Callable, Dict, List, Optional

from lean_compat import f64_from_bits, f64_to_bits

Adapter = Callable[[List[Any]], Any]


def load_vectors(path: str) -> List[Dict[str, Any]]:
    vectors = []
    with open(path, encoding="utf-8") as fh:
        for lineno, line in enumerate(fh, 1):
            line = line.strip()
            if not line:
                continue
            v = json.loads(line)
            for key in ("name", "fn", "args", "expected"):
                if key not in v:
                    raise ValueError(f"{path}:{lineno}: vector is missing {key!r}")
            vectors.append(v)
    return vectors


def decode_f64(value: Any) -> Any:
    """Turn every `{"f64": "<bits>"}` into the exact float it encodes."""
    if isinstance(value, dict):
        if set(value) == {"f64"}:
            return f64_from_bits(int(value["f64"]))
        return {k: decode_f64(v) for k, v in value.items()}
    if isinstance(value, list):
        return [decode_f64(v) for v in value]
    return value


def same(expected: Any, actual: Any) -> bool:
    """Structural equality; floats compare bit for bit, with any NaN equal to any NaN."""
    if isinstance(expected, float) or isinstance(actual, float):
        # A Lean Float decodes to a Python float; an int on one side is a type error.
        if not (isinstance(expected, float) and isinstance(actual, float)):
            return False
        if math.isnan(expected) and math.isnan(actual):
            return True
        return f64_to_bits(expected) == f64_to_bits(actual)  # 0.0 and -0.0 differ
    if isinstance(expected, bool) or isinstance(actual, bool):
        return type(expected) is type(actual) and expected == actual
    if isinstance(expected, dict):
        return (
            isinstance(actual, dict)
            and expected.keys() == actual.keys()
            and all(same(expected[k], actual[k]) for k in expected)
        )
    if isinstance(expected, list):
        return (
            isinstance(actual, (list, tuple))
            and len(expected) == len(actual)
            and all(same(e, a) for e, a in zip(expected, actual))
        )
    return expected == actual


def check_vectors(
    path: str,
    adapters: Dict[str, Adapter],
    *,
    max_report: int = 10,
    only: Optional[List[str]] = None,
) -> Counter:
    """Replay every vector; raise AssertionError listing the first mismatches.

    Returns the number of vectors checked per function.
    """
    vectors = load_vectors(path)
    if not vectors:
        raise AssertionError(f"{path} holds no vectors")
    missing = sorted({v["fn"] for v in vectors} - adapters.keys())
    if missing:
        raise AssertionError(f"no adapter for Lean function(s): {', '.join(missing)}")
    checked: Counter = Counter()
    failures = []
    for v in vectors:
        if only is not None and v["fn"] not in only:
            continue
        expected = decode_f64(v["expected"])
        try:
            actual = adapters[v["fn"]](decode_f64(v["args"]))
        except Exception as exc:  # report, do not stop at the first crash
            failures.append(f"{v['name']}: raised {type(exc).__name__}: {exc}\n  args={v['args']}")
        else:
            if not same(expected, actual):
                failures.append(
                    f"{v['name']}:\n  args={v['args']}\n  expected={v['expected']}\n  actual={actual}"
                )
        checked[v["fn"]] += 1
    if failures:
        shown = "\n".join(failures[:max_report])
        raise AssertionError(f"{len(failures)} of {sum(checked.values())} vectors failed\n{shown}")
    return checked
