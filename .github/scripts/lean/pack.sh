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
want=$(gh api "repos/leanprover/lean4/releases/tags/$tag" --jq ".assets[] | select(.name == \"$asset\") | .digest")
[ -n "$want" ] || { echo "$asset has no digest on release $tag" >&2; exit 1; }
tmp=$(mktemp -d)
gh release download "$tag" --repo leanprover/lean4 --pattern "$asset" --dir "$tmp"
got=sha256:$(sha256sum "$tmp/$asset" | cut -d' ' -f1)
[ "$got" = "$want" ] || { echo "$asset is $got, GitHub recorded $want" >&2; exit 1; }
zstd -dc "$tmp/$asset" | gzip -6 > "$OUT"
