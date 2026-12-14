#!/usr/bin/env python3
"""Check that a port's conformance test catches deliberate bugs.

    python3 mutation_test.py --mutations mutations.json --port-dir DIR \\
        [--abs-env NAME ...] -- COMMAND ...

The port directory's files are copied to a scratch directory, where COMMAND
(the conformance test) must pass unchanged. Then, for each mutation in the
list, a fresh copy gets that one edit and COMMAND must fail by reporting
vectors that disagree with Lean ("N of M vectors failed", as the plugin's
conformance.py and conformance.ts print). A mutation that leaves the test
green means the vectors are too weak; one that breaks the test some other way
(a syntax error, a missing import) is reported as invalid.

In COMMAND, `{python}` is this Python interpreter and `{abs:PATH}` is PATH made
absolute, for tools named relative to the starting directory (Bazel runfiles).
`--abs-env NAME` makes the path in environment variable NAME absolute, so the
copied test still finds the vector file; set CONFORMANCE_VECTORS when the test's
default path is relative to its own directory.

The mutation list is a `lean.mutation.v1.MutationSet` (mutation.proto) in
proto3 JSON form. Python 3.9 or later, standard library only.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from typing import Dict, List, Optional, Tuple

FIELDS = {"name", "file", "find", "replace", "why"}
FAILED = re.compile(r"(\d+) of (\d+) vectors failed")


def load_mutations(path: str) -> List[Dict[str, str]]:
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    if not isinstance(data, dict) or set(data) - {"mutations"}:
        raise SystemExit(f"{path}: expected an object with only a 'mutations' field")
    mutations = data.get("mutations", [])
    names = set()
    for i, m in enumerate(mutations):
        unknown = set(m) - FIELDS
        if unknown:
            raise SystemExit(f"{path}: mutation {i} has unknown field(s) {sorted(unknown)}")
        for field in ("name", "file", "find"):
            if not m.get(field):
                raise SystemExit(f"{path}: mutation {i} needs a non-empty '{field}'")
        if m["name"] in names:
            raise SystemExit(f"{path}: duplicate mutation name {m['name']!r}")
        names.add(m["name"])
    if not mutations:
        raise SystemExit(f"{path}: no mutations")
    return mutations


def resolve(arg: str) -> str:
    arg = arg.replace("{python}", sys.executable)
    return re.sub(r"\{abs:([^}]+)\}", lambda m: os.path.abspath(m.group(1)), arg)


def copy_port(src: str, dst: str) -> None:
    for name in os.listdir(src):
        path = os.path.join(src, name)
        if os.path.isfile(path):  # follows symlinks, as in Bazel runfiles
            shutil.copyfile(path, os.path.join(dst, name))


def run(command: List[str], cwd: str, env: Dict[str, str]) -> Tuple[int, str]:
    proc = subprocess.run(
        command, cwd=cwd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True
    )
    return proc.returncode, proc.stdout


def child_env(port_copy: str, abs_env: List[str]) -> Dict[str, str]:
    env = dict(os.environ)
    for name in abs_env:
        if name not in env:
            raise SystemExit(f"--abs-env {name}: not set")
        env[name] = os.path.abspath(env[name])
    # Python ports import their modules from the copy, never from the original.
    env.pop("PYTHONSAFEPATH", None)
    env["PYTHONPATH"] = port_copy
    return env


def apply(path: str, find: str, replace: str) -> Optional[str]:
    with open(path, encoding="utf-8") as f:
        text = f.read()
    count = text.count(find)
    if count != 1:
        return f"'find' occurs {count} times in {os.path.basename(path)}, not once"
    with open(path, "w", encoding="utf-8") as f:
        f.write(text.replace(find, replace))
    return None


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--mutations", required=True)
    parser.add_argument("--port-dir", required=True)
    parser.add_argument("--abs-env", action="append", default=[])
    parser.add_argument("command", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    command = [resolve(a) for a in args.command if a != "--"]
    if not command:
        parser.error("give the test command after --")
    mutations = load_mutations(args.mutations)
    port_dir = os.path.abspath(args.port_dir)

    with tempfile.TemporaryDirectory() as scratch:
        base = os.path.join(scratch, "unmutated")
        os.mkdir(base)
        copy_port(port_dir, base)
        code, out = run(command, base, child_env(base, args.abs_env))
        if code != 0:
            print(out)
            print(f"FAIL: the unmutated test fails in a copy of {args.port_dir}; fix that first.")
            return 1
        print("unmutated  passes")

        survivors, invalid = [], []
        for m in mutations:
            copy = os.path.join(scratch, m["name"])
            os.mkdir(copy)
            copy_port(port_dir, copy)
            target = os.path.join(copy, m["file"])
            if not os.path.isfile(target):
                invalid.append((m, f"no file {m['file']} in the port directory"))
                print(f"invalid    {m['name']}: no file {m['file']}")
                continue
            problem = apply(target, m["find"], m.get("replace", ""))
            if problem:
                invalid.append((m, problem))
                print(f"invalid    {m['name']}: {problem}")
                continue
            code, out = run(command, copy, child_env(copy, args.abs_env))
            hit = FAILED.search(out)
            if code != 0 and hit:
                print(f"caught     {m['name']}: {hit.group(1)} of {hit.group(2)} vectors failed")
            elif code == 0:
                survivors.append(m)
                print(f"SURVIVED   {m['name']}: {m.get('why', '')}")
            else:
                invalid.append((m, "the test failed without reporting vector mismatches"))
                print(f"invalid    {m['name']}: the test failed without reporting vector mismatches")
                print("\n".join("    " + line for line in out.strip().splitlines()[-8:]))

    if survivors:
        print(f"\nFAIL: {len(survivors)} mutation(s) survived. Add vectors that cover them:")
        for m in survivors:
            print(f"  {m['name']} ({m['file']}): {m.get('why', '')}")
    if invalid:
        print(f"\nFAIL: {len(invalid)} mutation(s) are invalid; fix the mutation list.")
    if survivors or invalid:
        return 1
    print(f"\nPASS: all {len(mutations)} mutations caught.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
