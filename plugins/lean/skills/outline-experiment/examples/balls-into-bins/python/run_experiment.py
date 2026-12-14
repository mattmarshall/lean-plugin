"""Run the preregistered balls-into-bins experiment.

    python3 run_experiment.py [--out ../results/results.json] [--check ../results/results.json]

1. Replays the Lean vectors. If the port disagrees with Lean on any small
   trial, it stops: a port that is not the procedure cannot measure it.
2. Reads the design Lean printed (`vectors/design.json`); nothing here restates
   sizes, choices, trial counts or the seed.
3. Runs every (n, d) cell with m = n and applies the decision rule from
   `BallsIntoBins/Experiment.lean`: H1 holds at n when the 95% normal
   confidence interval of mean(d=1) - mean(d=2) lies above zero.

`--check` fails unless the fresh result matches the committed one, so a change
to the procedure, the design or the port cannot silently change the record.
Trial outcomes, means and verdicts must match exactly. Standard deviations
and interval ends may differ by 1e-9: `statistics.stdev` rounds its last bit
differently in Python 3.9 and 3.12, and TypeScript computes it a third way.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import statistics
import sys

from balls_into_bins import max_load, trial, trial_seeds
from conformance import check_vectors
from test_conformance import ADAPTERS

HERE = os.path.dirname(os.path.abspath(__file__))
VECTORS = os.environ.get("CONFORMANCE_VECTORS", os.path.join(HERE, "..", "vectors", "balls_into_bins.jsonl"))
DESIGN = os.environ.get("EXPERIMENT_DESIGN", os.path.join(HERE, "..", "vectors", "design.json"))


def summarize(xs):
    return {"mean": statistics.fmean(xs), "sd": statistics.stdev(xs), "trials": len(xs)}


def run(design):
    seeds = trial_seeds(design["seed"], design["trials"])
    cells = []
    for n in design["sizes"]:
        for d in design["choices"]:
            loads = [max_load(trial(n, n, d, s)) for s in seeds]
            cells.append({"n": n, "d": d, "max_load": summarize(loads)})
            print(f"n={n} d={d} done", file=sys.stderr)

    def cell(n, d):
        return next(c["max_load"] for c in cells if c["n"] == n and c["d"] == d)

    verdicts = []
    for n in design["sizes"]:
        one, two = cell(n, 1), cell(n, 2)
        diff = one["mean"] - two["mean"]
        se = math.sqrt(one["sd"] ** 2 / one["trials"] + two["sd"] ** 2 / two["trials"])
        lo, hi = diff - 1.96 * se, diff + 1.96 * se
        verdicts.append({"n": n, "diff": diff, "ci95": [lo, hi], "h1_holds": lo > 0})

    gaps = [v["diff"] for v in verdicts]
    return {
        "design": design,
        "cells": cells,
        "verdicts": verdicts,
        "h1_supported": all(v["h1_holds"] for v in verdicts),
        "gap_widens_with_n": all(a < b for a, b in zip(gaps, gaps[1:])),
    }


def mismatches(recorded, result):
    """Differences between two results; floats from `sd` and `ci95` get 1e-9."""

    def close(a, b):
        return math.isclose(a, b, rel_tol=1e-9, abs_tol=1e-9)

    problems = []
    for key in ("design", "h1_supported", "gap_widens_with_n"):
        if recorded.get(key) != result[key]:
            problems.append(f"{key}: recorded {recorded.get(key)!r}, computed {result[key]!r}")
    pairs = list(zip(recorded.get("cells", []), result["cells"])) + list(
        zip(recorded.get("verdicts", []), result["verdicts"]))
    if len(pairs) != len(result["cells"]) + len(result["verdicts"]):
        problems.append("different number of cells or verdicts")
    for r, c in pairs:
        r_ml, c_ml = r.get("max_load", {}), c.get("max_load", {})
        exact = (r.get("n"), r.get("d"), r.get("diff"), r.get("h1_holds"), r_ml.get("mean"), r_ml.get("trials"))
        if exact != (c.get("n"), c.get("d"), c.get("diff"), c.get("h1_holds"), c_ml.get("mean"), c_ml.get("trials")):
            problems.append(f"recorded {r}, computed {c}")
        elif "sd" in c_ml and not close(r_ml["sd"], c_ml["sd"]):
            problems.append(f"sd: recorded {r}, computed {c}")
        elif "ci95" in c and not all(close(a, b) for a, b in zip(r["ci95"], c["ci95"])):
            problems.append(f"ci95: recorded {r}, computed {c}")
    return problems


def print_table(result):
    print("| n | mean max load d=1 | mean max load d=2 | difference (95% CI) | H1 |")
    print("|---:|---:|---:|---|---|")
    for v in result["verdicts"]:
        one, two = (
            next(c["max_load"]["mean"] for c in result["cells"] if c["n"] == v["n"] and c["d"] == d) for d in (1, 2)
        )
        lo, hi = v["ci95"]
        print(f"| {v['n']} | {one:.2f} | {two:.2f} | {v['diff']:.2f} ({lo:.2f}, {hi:.2f}) | "
              f"{'holds' if v['h1_holds'] else 'does not hold'} |")
    print(f"\nH1 supported: {result['h1_supported']}; gap widens with n: {result['gap_widens_with_n']}")


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--out", help="write results JSON here")
    ap.add_argument("--check", help="fail unless the result equals this committed JSON")
    args = ap.parse_args(argv)

    checked = check_vectors(VECTORS, ADAPTERS)
    print(f"conformance: {sum(checked.values())} Lean vectors reproduced", file=sys.stderr)

    with open(DESIGN, encoding="utf-8") as fh:
        design = json.load(fh)
    result = run(design)
    print_table(result)

    if args.out:
        os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
        with open(args.out, "w", encoding="utf-8") as fh:
            json.dump(result, fh, indent=2)
            fh.write("\n")
    if args.check:
        with open(args.check, encoding="utf-8") as fh:
            recorded = json.load(fh)
        problems = mismatches(recorded, result)
        if problems:
            print(f"{args.check} disagrees with this run (rerun with --out to update it, and say why):",
                  *problems, sep="\n", file=sys.stderr)
            return 1
        print(f"matches {args.check}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
