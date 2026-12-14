"""Exact port of `Conformance.SplitMix64` (Lean). Every step wraps to 64 bits."""

from __future__ import annotations

from typing import List, Tuple

MASK = (1 << 64) - 1
GAMMA = 0x9E3779B97F4A7C15


class SplitMix64:
    __slots__ = ("state",)

    def __init__(self, state: int) -> None:
        self.state = state & MASK

    def next(self) -> Tuple[int, "SplitMix64"]:
        """The next output and the advanced generator (the Lean value is immutable)."""
        s = (self.state + GAMMA) & MASK
        z = ((s ^ (s >> 30)) * 0xBF58476D1CE4E5B9) & MASK
        z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) & MASK
        return z ^ (z >> 31), SplitMix64(s)

    def below(self, n: int) -> Tuple[int, "SplitMix64"]:
        """A value in [0, n) by `z % n`; 0 when n == 0 (matches Lean)."""
        z, g = self.next()
        return (0 if n == 0 else z % n), g

    def take(self, k: int) -> List[int]:
        out, g = [], self
        for _ in range(k):
            z, g = g.next()
            out.append(z)
        return out


assert SplitMix64(0).next()[0] == 0xE220A8397B1DCDAF
