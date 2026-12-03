#!/usr/bin/env bash
# build action's pack step, run in the Mathlib tree: install our Lean, lake build Mathlib, pack the tree as parts
# of at most ~1.9GB next to $OUT: <OUT minus .tar.gz>.NN.tar.gz, all extracted into one empty directory
set -euo pipefail
src=$PWD
pin=$(cat "$GITHUB_WORKSPACE/.github/scripts/lean/version")
want=$(sed 's#.*:##' lean-toolchain)
if [ "$want" != "$pin" ]; then
  echo "Mathlib wants Lean $want but .github/scripts/lean/version pins $pin: bump both together" >&2
  exit 1
fi

# our own Lean, the newest release of the pinned version
tag=$(gh release list --repo "$GITHUB_REPOSITORY" --limit 1000 --json tagName --jq '.[].tagName' |
  grep "^lean-$pin-d5\." | sort -V | tail -1)
[ -n "$tag" ] || { echo "no lean-$pin release yet: run the lean workflow first" >&2; exit 1; }
tc=$RUNNER_TEMP/toolchain
rm -rf "$tc" && mkdir -p "$tc/dl"
gh release download "$tag" --repo "$GITHUB_REPOSITORY" --dir "$tc/dl" --pattern SHA256SUMS --pattern "*.$PLATFORM_OS-$PLATFORM_ARCH.tar.gz"
(cd "$tc/dl" && sha256sum -c --ignore-missing SHA256SUMS)
tar -C "$tc" -xzf "$tc"/dl/*.tar.gz
export PATH=$(echo "$tc"/lean-*/bin):$PATH
lean --version
echo "lean release $tag"

# lake resumes from the restored .lake; a timeout fails the step, and the workflow saves .lake anyway
timeout 18000 lake build Mathlib
lake build --no-build Mathlib
echo "$(find .lake/build/lib/lean/Mathlib -name '*.olean' | wc -l) Mathlib oleans"

# parts: files in path order, greedily filled to 4GiB, which gzips to well under the 2GB asset limit
list=$(mktemp -d)
find . \( -type f -o -type l \) -printf '%s %p\n' | LC_ALL=C sort -k2 |
  awk -v dir="$list" 'BEGIN { i = 1; t = 0 } {
    if (t + $1 > 4294967296 && t > 0) { i++; t = 0 }
    t += $1; sub(/^[0-9]+ /, ""); print > sprintf("%s/%02d", dir, i) }'
base=${OUT%.tar.gz}
for l in "$list"/*; do
  part="$base.$(basename "$l").tar.gz"
  tar -C "$src" --transform 's,^\./,mathlib/,' -T "$l" -cf - | gzip -6 > "$part"
  size=$(stat -c %s "$part")
  echo "$(basename "$part") $size"
  [ "$size" -lt 2000000000 ] || { echo "$part is over the 2GB asset limit, lower the 4GiB budget" >&2; exit 1; }
done
