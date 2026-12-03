#!/usr/bin/env bash
# prints skip=true when this repo already has a release of the upstream commit, skip=false otherwise
# usage: released.sh <id prefix> <upstream sha>; FORCE=true never skips; needs GH_TOKEN and GITHUB_REPOSITORY
set -euo pipefail
prefix=$1 sha=$2
if [ "${FORCE:-}" != true ] &&
  gh release list --repo "$GITHUB_REPOSITORY" --limit 1000 --json tagName --jq '.[].tagName' |
  grep -q "^$prefix-.*-g${sha:0:9}\$"; then
  echo skip=true
else
  echo skip=false
fi
