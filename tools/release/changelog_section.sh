#!/usr/bin/env bash
# Prints the CHANGELOG.md section for VERSION (the lines under "## VERSION (")
# and fails if there is none. The release job uses it as the release notes.
set -euo pipefail
version=${1:?usage: changelog_section.sh VERSION}
cd "$(git rev-parse --show-toplevel)"
section=$(awk -v heading="## $version (" '
  index($0, heading) == 1 { on = 1; next }
  on && /^## / { exit }
  on { print }
' CHANGELOG.md | sed -e '/./,$!d')
if [ -z "$section" ]; then
  echo "::error file=CHANGELOG.md::CHANGELOG.md has no section headed '## $version (<date>)'" >&2
  exit 1
fi
printf '%s\n' "$section"
