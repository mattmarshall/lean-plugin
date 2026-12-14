#!/usr/bin/env bash
# Runs the plugin's end-to-end eval case (plugins/lean/evals/e2e-*), which
# starts Claude in an empty folder and has it build a Lean-checked project with
# Bazel. Extra arguments go to `claude plugin eval`, for example
# `--keep-temp --json result.json`.
#
# The case runs in the eval's OS sandbox, which reaches only the hosts granted
# here: the plugin's `network.hosts`, one `WebFetch(domain:...)` grant each.
# `--scaffold` runs the case's scaffold.sh, which downloads Bazel into the eval
# HOME and puts Bazel in batch mode (see the comments there).
set -euo pipefail
cd "$(dirname "$0")/.."

grants=(Bash Write Edit)
while IFS= read -r host; do
  grants+=("WebFetch(domain:${host})")
done < <(python3 -c '
import json
with open("plugins/lean/.claude-plugin/plugin.json") as f:
    print("\n".join(json.load(f)["network"]["hosts"]))
')

exec claude plugin eval plugins/lean --tag e2e --ablation none --scaffold \
  --no-publish --allow-tools "${grants[@]}" "$@"
