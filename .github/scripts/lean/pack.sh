#!/usr/bin/env bash
# build action's pack step: republish leanprover/lean4's own release archive for this platform as $OUT, after
# checking it against the sha256 GitHub recorded for the asset. Upstream's release is built with its own LLVM and an
# old-glibc sysroot, and a build from source with a distribution compiler does not behave like it (Batteries'
# Float lemmas fail to elaborate), so the archive is what we keep, not a rebuild.
set -euo pipefail
case $PLATFORM_OS/$PLATFORM_ARCH in
  linux/amd64) up=linux ;;
  linux/arm64) up=linux_aarch64 ;;
  darwin/amd64) up=darwin ;;
  darwin/arm64) up=darwin_aarch64 ;;
  *) echo "no Lean release for $PLATFORM_OS/$PLATFORM_ARCH" >&2; exit 1 ;;
esac
tag=v${VERSION#lean-v}
tag=${tag%%-d5.*}
asset=lean-${tag#v}-$up.tar.zst
# no token: the build job has none, and these are public
cu() { curl -fsSL --retry 4 --retry-all-errors "$@"; }
want=$(cu "https://api.github.com/repos/leanprover/lean4/releases/tags/$tag" | jq -r --arg a "$asset" '.assets[] | select(.name == $a) | .digest')
[ -n "$want" ] && [ "$want" != null ] || { echo "$asset has no digest on release $tag" >&2; exit 1; }
tmp=$(mktemp -d)
cu -o "$tmp/$asset" "https://github.com/leanprover/lean4/releases/download/$tag/$asset"
got=sha256:$(sha256sum "$tmp/$asset" | cut -d' ' -f1)
[ "$got" = "$want" ] || { echo "$asset is $got, GitHub recorded $want" >&2; exit 1; }
zstd -dc "$tmp/$asset" | gzip -6 > "$OUT"
