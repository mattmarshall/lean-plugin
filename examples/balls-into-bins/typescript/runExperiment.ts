/**
 * Run the preregistered balls-into-bins experiment; the TypeScript twin of
 * `python/run_experiment.py`.
 *
 *     node runExperiment.ts [--check ../results/results.json]
 *
 * It replays the Lean vectors first and stops on any disagreement, reads the
 * design Lean printed, and applies the decision rule from
 * `BallsIntoBins/Experiment.lean`. `--check` compares with the committed
 * Python result: trial outcomes, means and verdicts must match exactly;
 * standard deviations and intervals to 1e-9, because Python's
 * `statistics.stdev` rounds once from exact arithmetic and this file does not.
 */
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { argv, env, exit, stderr } from "node:process";
import { fileURLToPath } from "node:url";
import { adapters, small } from "./adapters.ts";
import { maxLoad, trial, trialSeeds } from "./ballsIntoBins.ts";
import { checkVectors, type Json, parseJson } from "./conformance.ts";
import { requireNat } from "./leanCompat.ts";

const here = dirname(fileURLToPath(import.meta.url));
const vectorsPath = env.CONFORMANCE_VECTORS ?? join(here, "..", "vectors", "balls_into_bins.jsonl");
const designPath = env.EXPERIMENT_DESIGN ?? join(here, "..", "vectors", "design.json");

interface Summary { mean: number; sd: number; trials: number }
interface Cell { n: number; d: number; max_load: Summary }
interface Verdict { n: number; diff: number; ci95: [number, number]; h1_holds: boolean }

function summarize(xs: number[]): Summary {
  const mean = xs.reduce((a, b) => a + b, 0) / xs.length;
  const ss = xs.reduce((a, x) => a + (x - mean) ** 2, 0);
  return { mean, sd: Math.sqrt(ss / (xs.length - 1)), trials: xs.length };
}

const checked = checkVectors(vectorsPath, adapters);
stderr.write(`conformance: ${[...checked.values()].reduce((a, b) => a + b, 0)} Lean vectors reproduced\n`);

const design = parseJson(readFileSync(designPath, "utf8")) as { [k: string]: Json };
const sizes = (design.sizes as Json[]).map((x) => small(x, "size"));
const choices = (design.choices as Json[]).map((x) => small(x, "choice"));
const seeds = trialSeeds(requireNat(design.seed as bigint, "seed"), small(design.trials, "trials"));

const cells: Cell[] = [];
for (const n of sizes) {
  for (const d of choices) {
    cells.push({ n, d, max_load: summarize(seeds.map((s) => maxLoad(trial(n, n, d, s)))) });
    stderr.write(`n=${n} d=${d} done\n`);
  }
}
const cell = (n: number, d: number): Summary => cells.find((c) => c.n === n && c.d === d)!.max_load;

const verdicts: Verdict[] = sizes.map((n) => {
  const [one, two] = [cell(n, 1), cell(n, 2)];
  const diff = one.mean - two.mean;
  const se = Math.sqrt(one.sd ** 2 / one.trials + two.sd ** 2 / two.trials);
  const lo = diff - 1.96 * se;
  return { n, diff, ci95: [lo, diff + 1.96 * se], h1_holds: lo > 0 };
});
const gaps = verdicts.map((v) => v.diff);
const h1Supported = verdicts.every((v) => v.h1_holds);
const gapWidens = gaps.every((g, i) => i === 0 || gaps[i - 1] < g);

console.log("| n | mean max load d=1 | mean max load d=2 | difference (95% CI) | H1 |");
console.log("|---:|---:|---:|---|---|");
for (const v of verdicts) {
  const [lo, hi] = v.ci95;
  console.log(
    `| ${v.n} | ${cell(v.n, 1).mean.toFixed(2)} | ${cell(v.n, 2).mean.toFixed(2)} | ` +
      `${v.diff.toFixed(2)} (${lo.toFixed(2)}, ${hi.toFixed(2)}) | ${v.h1_holds ? "holds" : "does not hold"} |`,
  );
}
console.log(`\nH1 supported: ${h1Supported}; gap widens with n: ${gapWidens}`);

const checkAt = argv.indexOf("--check");
if (checkAt >= 0) {
  const path = argv[checkAt + 1];
  const recorded = JSON.parse(readFileSync(path, "utf8"));
  const close = (a: number, b: number) => Math.abs(a - b) <= 1e-9 * Math.max(1, Math.abs(a), Math.abs(b));
  const problems: string[] = [];
  if (recorded.cells.length !== cells.length) problems.push("cell count differs");
  recorded.cells.forEach((r: Cell, i: number) => {
    const c = cells[i];
    if (!c || r.n !== c.n || r.d !== c.d || r.max_load.mean !== c.max_load.mean || r.max_load.trials !== c.max_load.trials || !close(r.max_load.sd, c.max_load.sd)) {
      problems.push(`cell ${i}: recorded ${JSON.stringify(r)}, computed ${JSON.stringify(c)}`);
    }
  });
  recorded.verdicts.forEach((r: Verdict, i: number) => {
    const v = verdicts[i];
    if (!v || r.n !== v.n || r.diff !== v.diff || r.h1_holds !== v.h1_holds || !close(r.ci95[0], v.ci95[0]) || !close(r.ci95[1], v.ci95[1])) {
      problems.push(`verdict ${i}: recorded ${JSON.stringify(r)}, computed ${JSON.stringify(v)}`);
    }
  });
  if (recorded.h1_supported !== h1Supported || recorded.gap_widens_with_n !== gapWidens) problems.push("conclusion differs");
  if (problems.length > 0) {
    stderr.write(`${path} disagrees with this run:\n${problems.join("\n")}\n`);
    exit(1);
  }
  stderr.write(`matches ${path}\n`);
}
