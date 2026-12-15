#!/usr/bin/env bash
# Publishes a GitHub release for the plugin version at COMMIT: tags COMMIT
# v<version> and uses the version's CHANGELOG.md section as the notes. Does
# nothing if that tag already exists. Needs GH_TOKEN with contents: write.
set -euo pipefail
commit=${1:?usage: release.sh COMMIT}
cd "$(git rev-parse --show-toplevel)"
version=$(git show "$commit:plugins/lean/.claude-plugin/plugin.json" | jq -r .version)
tag="v$version"
if git ls-remote --exit-code --tags origin "refs/tags/$tag" >/dev/null; then
  echo "$tag already exists; nothing to release."
  exit 0
fi
notes=$(mktemp)
tools/release/changelog_section.sh "$version" >"$notes"
gh release create "$tag" --target "$commit" --title "lean $version" --notes-file "$notes"
