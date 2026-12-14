"""Lean 4 arithmetic semantics for Python translations.

Python's operators disagree with Lean's on exactly the cases a model's edge
cases exercise. Use these helpers wherever the Lean source uses the matching
operator; each docstring names the Lean expression it reproduces. Checked
against Lean v4.30.0-rc2 and v4.32.2.

Python 3.9+ and the standard library only.
"""

from __future__ import annotations

import math
import struct

U64_MASK = (1 << 64) - 1


def require_nat(value: int, what: str = "value") -> int:
    """Reject a negative int where Lean has a `Nat`."""
    if not isinstance(value, int) or isinstance(value, bool) or value < 0:
        raise ValueError(f"{what} must be a natural number, got {value!r}")
    return value


def nat_sub(a: int, b: int) -> int:
    """`a - b` on `Nat`: truncates at zero (`3 - 5 = 0`)."""
    return a - b if a >= b else 0


def nat_div(a: int, b: int) -> int:
    """`a / b` on `Nat`: floor division, and `a / 0 = 0`."""
    return 0 if b == 0 else a // b


def nat_mod(a: int, b: int) -> int:
    """`a % b` on `Nat`: and `a % 0 = a`."""
    return a if b == 0 else a % b


def int_emod(a: int, b: int) -> int:
    """`a % b` on `Int`: Euclidean, never negative (`7 % -2 = 1`); `a % 0 = a`."""
    return a if b == 0 else a % abs(b)


def int_ediv(a: int, b: int) -> int:
    """`a / b` on `Int`: Euclidean (`7 / -2 = -3`, `-7 / 2 = -4`); `a / 0 = 0`.

    Python's `//` floors instead, so `7 // -2 == -4` disagrees with Lean.
    """
    if b == 0:
        return 0
    return (a - int_emod(a, b)) // b


def int_tdiv(a: int, b: int) -> int:
    """`Int.tdiv a b`: rounds toward zero (`-7` tdiv `2` = `-3`); `a` tdiv `0` = `0`."""
    if b == 0:
        return 0
    q = abs(a) // abs(b)
    return q if (a >= 0) == (b > 0) else -q


def u64(x: int) -> int:
    """Wrap to `UInt64` (`0 - 1 = 2^64 - 1`)."""
    return x & U64_MASK


def uint(bits: int, x: int) -> int:
    """Wrap to `UInt8`/`UInt16`/`UInt32`/`UInt64` by bit width."""
    return x & ((1 << bits) - 1)


def float_round(x: float) -> float:
    """`Float.round`: half away from zero (`2.5 -> 3`, `-2.5 -> -3`).

    Python's `round` rounds half to even (`round(2.5) == 2`).
    """
    if math.isnan(x) or math.isinf(x):
        return x
    f = math.floor(abs(x))
    r = f + 1.0 if abs(x) - f >= 0.5 else f
    return math.copysign(r, x)


def float_to_uint64(x: float) -> int:
    """`Float.toUInt64`: saturates; negative and NaN give 0."""
    if math.isnan(x) or x <= 0:
        return 0
    if x >= 2.0**64:
        return U64_MASK
    return int(x)


def f64_from_bits(bits: int) -> float:
    """Decode the exact double that Lean's `Float.toBits` produced."""
    return struct.unpack("<d", struct.pack("<Q", bits))[0]


def f64_to_bits(x: float) -> int:
    """Lean's `Float.toBits`."""
    return struct.unpack("<Q", struct.pack("<d", x))[0]
