#!/usr/bin/env python3
"""PostToolUse hook: after Claude writes a .lean file, report proof escapes.

An escape is anything that lets a file compile without the kernel checking
the claim: `sorry`, `admit`, `native_decide` (or `decide +native`), a new
`axiom`, `unsafe`, `@[implemented_by]` and `@[extern]`. The hook never
blocks. It tells Claude where the escapes are so the outline's assurance
ledger stays honest. Comments and string literals are ignored.

Input: the hook event as JSON on stdin. Output: JSON with
`hookSpecificOutput.additionalContext`, or nothing when the file is clean.

As a command, it audits files instead and exits 1 if any has an escape:

    python3 proof_guard.py $(git ls-files '*.lean')
"""

from __future__ import annotations

import json
import os
import re
import sys

ESCAPES = [
    ("sorry", re.compile(r"(?<![\w.'])sorry(?![\w'])"), "an unproved goal"),
    ("admit", re.compile(r"(?<![\w.'])admit(?![\w'])"), "an unproved goal"),
    ("native_decide", re.compile(r"(?<![\w.'])native_decide(?![\w'])|\bdecide\s*\+native\b"),
     "trusts the compiler through the Lean.ofReduceBool axiom"),
    ("axiom", re.compile(r"^\s*(?:@\[[^\]]*\]\s*)?(?:private\s+|protected\s+)?axiom\s", re.M),
     "a new axiom"),
    ("unsafe", re.compile(r"(?<![\w.'])unsafe(?![\w'])"), "code the kernel does not check"),
    ("implemented_by", re.compile(r"@\[\s*implemented_by\b"), "runtime code that differs from the logic"),
    ("extern", re.compile(r"@\[\s*extern\b"), "runtime code outside Lean"),
]


def strip_comments_and_strings(src: str) -> str:
    """Blank out comments (nested `/- -/`, `--`) and string literals, keeping newlines."""
    out = []
    i, n, depth = 0, len(src), 0
    while i < n:
        c = src[i]
        if depth:
            if src.startswith("/-", i):
                depth += 1
                out.append("  ")
                i += 2
            elif src.startswith("-/", i):
                depth -= 1
                out.append("  ")
                i += 2
            else:
                out.append("\n" if c == "\n" else " ")
                i += 1
        elif src.startswith("/-", i):
            depth = 1
            out.append("  ")
            i += 2
        elif src.startswith("--", i):
            j = src.find("\n", i)
            j = n if j < 0 else j
            out.append(" " * (j - i))
            i = j
        elif c == '"':
            j = i + 1
            while j < n and src[j] != '"':
                j += 2 if src[j] == "\\" else 1
            j = min(j + 1, n)
            out.append("".join("\n" if ch == "\n" else " " for ch in src[i:j]))
            i = j
        elif c == "'" and i + 2 < n and (src[i + 2] == "'" or (src[i + 1] == "\\" and i + 3 < n and src[i + 3] == "'")):
            j = i + (4 if src[i + 1] == "\\" else 3)
            out.append(" " * (j - i))
            i = j
        else:
            out.append(c)
            i += 1
    return "".join(out)


def find_escapes(src: str):
    clean = strip_comments_and_strings(src)
    starts = [0] + [m.end() for m in re.finditer("\n", clean)]
    found = {}
    for name, pattern, why in ESCAPES:
        for m in pattern.finditer(clean):
            line = next(k for k in range(len(starts), 0, -1) if starts[k - 1] <= m.start())
            found.setdefault(name, (why, []))[1].append(line)
    return found


def audit(paths) -> int:
    dirty = 0
    for path in paths:
        with open(path, encoding="utf-8", errors="replace") as fh:
            found = find_escapes(fh.read())
        for name, (why, lines) in sorted(found.items()):
            dirty += 1
            for line in lines:
                print(f"{path}:{line}: {name} ({why})")
    return 1 if dirty else 0


def main() -> int:
    if len(sys.argv) > 1:
        return audit(sys.argv[1:])
    try:
        event = json.load(sys.stdin)
    except ValueError:
        return 0
    path = (event.get("tool_input") or {}).get("file_path") or ""
    if not path.endswith(".lean") or not os.path.isfile(path):
        return 0
    with open(path, encoding="utf-8", errors="replace") as fh:
        found = find_escapes(fh.read())
    if not found:
        return 0
    parts = []
    for name, (why, lines) in found.items():
        shown = ", ".join(str(n) for n in lines[:8]) + (" ..." if len(lines) > 8 else "")
        parts.append(f"`{name}`, {why}, on line{'s' if len(lines) > 1 else ''} {shown}")
    message = (
        f"{os.path.basename(path)} now contains proof escapes: " + "; ".join(parts) + ". "
        "A theorem that depends on one is not proven: list it as 'stated' in the outline's "
        "assurance ledger, or finish the proof. Do not report it as proven, and audit the "
        "headline theorems with `#print axioms` or rules_lean's lean_axiom_test."
    )
    json.dump({"hookSpecificOutput": {"hookEventName": "PostToolUse", "additionalContext": message}}, sys.stdout)
    return 0


if __name__ == "__main__":
    sys.exit(main())
