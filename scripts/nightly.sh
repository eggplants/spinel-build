#!/usr/bin/env bash
set -euo pipefail

run=(gh workflow run release.yml)
if [ "${1:-}" = -n ]; then
  run=(echo "${run[@]}")
fi
since=${SINCE:-2026.11.29}

if [ -n "$(gh run list -w release.yml --json status --jq '.[] | select(.status != "completed") | .status')" ]; then
  echo "- skipped: release.yml is running"
  exit
fi

released=$(gh api --paginate 'repos/{owner}/{repo}/releases' --jq '.[].tag_name')

dispatch() {
  local version=$1 ref=$2 latest=$3
  if grep -qxF -- "$version" <<< "$released"; then
    echo "- $version: released"
    return
  fi
  "${run[@]}" -f ref="$ref" -f latest="$latest"
  released+=$'\n'$version
  echo "- $version: dispatched"
}

tags=$(git ls-remote --tags --refs https://github.com/matz/spinel.git |
  sed 's|.*refs/tags/||' |
  grep -E '^[0-9]{4}\.[0-9]{2}\.[0-9]{2}(\.[0-9].*)?$' |
  sort -V)
newest=$(tail -n1 <<< "$tags")
while IFS= read -r tag; do
  printf '%s\n' "$since" "$tag" | sort -VC || continue
  latest=false
  [ "$tag" = "$newest" ] && latest=true
  dispatch "$tag" "$tag" "$latest"
done <<< "$tags"

head=$("$(dirname "$0")/dist.sh" -n)
get() { sed -n "s/^$1=//p" <<< "$head"; }
latest=true
[ "$(get prerelease)" = true ] && latest=false
dispatch "$(get version)" "$(get sha)" "$latest"
