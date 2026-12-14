/** Exact port of `Conformance.SplitMix64` (Lean). Every step wraps to 64 bits. */

const GAMMA = 0x9e3779b97f4a7c15n;

export class SplitMix64 {
  readonly state: bigint;

  constructor(state: bigint) {
    this.state = BigInt.asUintN(64, state);
  }

  /** The next output and the advanced generator (the Lean value is immutable). */
  next(): [bigint, SplitMix64] {
    const s = BigInt.asUintN(64, this.state + GAMMA);
    let z = BigInt.asUintN(64, (s ^ (s >> 30n)) * 0xbf58476d1ce4e5b9n);
    z = BigInt.asUintN(64, (z ^ (z >> 27n)) * 0x94d049bb133111ebn);
    return [z ^ (z >> 31n), new SplitMix64(s)];
  }

  /** A value in [0, n) by `z % n`; 0 when n is 0 (matches Lean). */
  below(n: bigint): [bigint, SplitMix64] {
    const [z, g] = this.next();
    return [n === 0n ? 0n : z % n, g];
  }

  take(k: number): bigint[] {
    const out: bigint[] = [];
    let g: SplitMix64 = this;
    for (let i = 0; i < k; i++) {
      const [z, g2] = g.next();
      out.push(z);
      g = g2;
    }
    return out;
  }
}

if (new SplitMix64(0n).next()[0] !== 0xe220a8397b1dcdafn) {
  throw new Error("SplitMix64 port is wrong: seed 0 must produce 0xE220A8397B1DCDAF first");
}
