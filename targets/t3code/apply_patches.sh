#!/usr/bin/env bash
# Apply every patch in targets/t3code/patches (or <patches_dir>) to <repo_dir> in sorted order.
# Usage: bazel run //targets/t3code:apply_patches -- <repo_dir> [patches_dir]
set -euo pipefail
shopt -s nullglob

if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
  echo "usage: $0 <repo_dir> [patches_dir]" >&2
  exit 2
fi

repo_dir=$(cd "$1" && pwd)
if [ "$#" -eq 2 ]; then
  patches_dir=$(cd "$2" && pwd)
else
  patches_dir=$(cd "targets/t3code/patches" && pwd)
fi

patches=("$patches_dir"/*.patch)
if [ "${#patches[@]}" -eq 0 ]; then
  echo "no patches found in $patches_dir" >&2
  exit 1
fi

for patch in "${patches[@]}"; do
  name=$(basename "$patch")
  echo "applying $name"
  if ! git -C "$repo_dir" apply --check "$patch"; then
    echo "patch failed to apply cleanly: $name" >&2
    exit 1
  fi
  git -C "$repo_dir" apply "$patch"
done

echo "applied ${#patches[@]} patches cleanly"
