#!/usr/bin/env bash
# Checks the plugin's release metadata.
#
#   check_version.sh           CHANGELOG.md has a section for plugin.json's version.
#   check_version.sh BASE_REV  Also, if anything users install (plugins/lean/
#                              other than evals/) changed since BASE_REV, the
#                              version went up. Installed copies update only
#                              when the version changes, so a change without a
#                              bump never reaches them.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
manifest=plugins/lean/.claude-plugin/plugin.json
version=$(jq -r .version "$manifest")
tools/release/changelog_section.sh "$version" >/dev/null
echo "CHANGELOG.md has a section for $version."

if [ $# -eq 0 ] || [ -z "$1" ]; then
  exit 0
fi
base=$(git merge-base "$1" HEAD)
if git diff --quiet "$base" HEAD -- plugins/lean ':(exclude)plugins/lean/evals'; then
  echo "Nothing users install changed since ${base:0:7}; no version bump needed."
  exit 0
fi
old=$(git show "$base:$manifest" | jq -r .version)
newest=$(printf '%s\n%s\n' "$old" "$version" | sort -V | tail -n 1)
if [ "$old" = "$version" ] || [ "$newest" != "$version" ]; then
  echo "::error file=$manifest::The plugin changed since ${base:0:7} but its version went from $old to $version. Installed copies update only when the version goes up: bump it here and in .claude-plugin/marketplace.json, and add a CHANGELOG.md section." >&2
  exit 1
fi
echo "The plugin changed and its version went up: $old -> $version."
