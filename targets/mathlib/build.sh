#!/usr/bin/env bash
# Build Mathlib against our pinned Lean toolchain and split the tree into <=2GB tar.gz parts.
# Usage: bazel run //targets/mathlib:build -- <src_dir> <out_prefix>
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "usage: $0 <src_dir> <out_prefix>" >&2
  exit 2
fi

src=$(cd "$1" && pwd)
base=$2
pin=$(tr -d '\r\n' < targets/lean/version)

cd "$src"
want=$(sed 's#.*:##' lean-toolchain)
if [ "$want" != "$pin" ]; then
  echo "Mathlib wants Lean $want but targets/lean/version pins $pin: bump both together" >&2
  exit 1
fi

tag=${LEAN_TAG:-}
[ -n "$tag" ] || { echo "LEAN_TAG is empty: the version job finds it" >&2; exit 1; }
asset=${tag%-g*}.${PLATFORM_OS:-linux}-${PLATFORM_ARCH:-amd64}.tar.gz
tc=${RUNNER_TEMP:-/tmp}/toolchain
rm -rf "$tc" && mkdir -p "$tc/dl"
for f in SHA256SUMS "$asset"; do
  curl -fsSL --retry 4 --retry-all-errors -o "$tc/dl/$f" "https://github.com/${GITHUB_REPOSITORY:-dominic-r/tip}/releases/download/$tag/$f"
done
(cd "$tc/dl" && sha256sum -c --ignore-missing SHA256SUMS)
tar -C "$tc" -xzf "$tc"/dl/*.tar.gz
lean_bin=$(find "$tc" -maxdepth 3 -name lean -type f | head -n 1)
export PATH="$(dirname "$lean_bin"):$PATH"
lean --version
echo "lean release $tag"

timeout 18000 lake build Mathlib
lake build --no-build Mathlib
echo "$(find .lake/build/lib/lean/Mathlib -name '*.olean' | wc -l) Mathlib oleans"

list=$(mktemp -d)
trap 'rm -rf "$list"' EXIT
find . \( -type f -o -type l \) -printf '%s %p\n' | LC_ALL=C sort -k2 |
  awk -v dir="$list" 'BEGIN { i = 1; t = 0 } {
    if (t + $1 > 4294967296 && t > 0) { i++; t = 0 }
    t += $1; sub(/^[0-9]+ /, ""); print > sprintf("%s/%02d", dir, i) }'
mkdir -p "$(dirname "$base")"
for l in "$list"/*; do
  part="$base.$(basename "$l").tar.gz"
  tar -C "$src" --transform 's,^\./,mathlib/,' -T "$l" -cf - | gzip -6 > "$part"
  size=$(stat -c %s "$part")
  echo "$(basename "$part") $size"
  [ "$size" -lt 2000000000 ] || { echo "$part is over the 2GB asset limit, lower the 4GiB budget" >&2; exit 1; }
done
