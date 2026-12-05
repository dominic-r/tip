#!/usr/bin/env bash
# Apply every patch in <patches_dir> to <repo_dir> in sorted order.
# Fails immediately if no patches exist or if any patch does not apply cleanly.
set -euo pipefail
shopt -s nullglob

if [ "$#" -ne 2 ]; then
  echo "usage: $0 <repo_dir> <patches_dir>" >&2
  exit 2
fi

repo_dir=$(cd "$1" && pwd)
patches_dir=$(cd "$2" && pwd)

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
