#!/usr/bin/env bash
set -euo pipefail

dry_run=false
if [ "${1:-}" = -n ]; then
  dry_run=true
  shift
fi
ref=${1:-}
repo=${2:-matz/spinel}
out=$PWD

if [[ $repo =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ && ! -d $repo ]]; then
  url=https://github.com/$repo.git
else
  url=$repo
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

git clone -q --filter=blob:none --no-checkout "$url" "$work/spinel"
cd "$work/spinel"

if [ -n "$ref" ]; then
  # a branch is only there as origin/<branch>
  if git rev-parse --verify -q "origin/$ref^{commit}" >/dev/null; then
    ref=origin/$ref
  fi
  if ! sha=$(git rev-parse --verify -q "$ref^{commit}"); then
    echo "error: $ref is not a tag, branch or commit of $repo" >&2
    exit 1
  fi
else
  sha=$(git rev-parse --verify HEAD)
fi

match=(--match '[0-9][0-9][0-9][0-9].[0-9][0-9].[0-9][0-9]'
       --match '[0-9][0-9][0-9][0-9].[0-9][0-9].[0-9][0-9].[0-9]*')
if version=$(git describe --tags --abbrev=10 "${match[@]}" "$sha" 2>/dev/null); then
  if [[ $version =~ ^(.*)-([0-9]+)-g[0-9a-f]+$ ]]; then
    release="${BASH_REMATCH[1]}+${BASH_REMATCH[2]}"
    prerelease=true
  else
    release=$version
    prerelease=false
  fi
else
  version="0000.00.00-g$(git rev-parse --short=10 "$sha")"
  release=unreleased
  prerelease=true
fi

# The native Windows build hangs before matz/spinel#13946 (merged as c887c4d0)
if git merge-base --is-ancestor c887c4d031b64cba1e07747b2ba2ab63ccc8048c "$sha" 2>/dev/null; then
  windows=true
else
  windows=false
fi

if git grep -q __ANDROID__ "$sha" -- lib/sp_io.h; then
  termux=true
else
  termux=false
fi

env=$(printf 'sha=%s\nversion=%s\nrelease=%s\nprerelease=%s\nwindows=%s\ntermux=%s' \
  "$sha" "$version" "$release" "$prerelease" "$windows" "$termux")
if [ "$dry_run" = true ]; then
  echo "$env"
  exit
fi

git checkout -q --detach "$sha"
make dist >&2
mv "build/dist/spinel-$release.tar.xz" "$out/spinel-dist.tar.xz"
echo "$env" | tee "$out/spinel-dist.env"
