#!/usr/bin/env bash
# Verify and unpack leanprover/lean4's official release archive for $PLATFORM_OS/$PLATFORM_ARCH into $STAGE_DIR.
set -euo pipefail
case "$PLATFORM_OS/$PLATFORM_ARCH" in
  linux/amd64) up=linux ;;
  linux/arm64) up=linux_aarch64 ;;
  darwin/amd64) up=darwin ;;
  darwin/arm64) up=darwin_aarch64 ;;
  *) echo "no Lean release for $PLATFORM_OS/$PLATFORM_ARCH" >&2; exit 1 ;;
esac

if [ "$VERSION" = "lean-dev" ]; then
  tag=$(tr -d '\r\n' < "$WORKSPACE_ROOT/targets/lean/version")
else
  tag=v${VERSION#lean-v}
  tag=${tag%%-d5.*}
fi

asset=lean-${tag#v}-$up.tar.zst
cu() { curl -fsSL --retry 4 --retry-all-errors "$@"; }
sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}
want=$(cu "https://api.github.com/repos/leanprover/lean4/releases/tags/$tag" | jq -r --arg a "$asset" '.assets[] | select(.name == $a) | .digest')
[ -n "$want" ] && [ "$want" != null ] || { echo "$asset has no digest on release $tag" >&2; exit 1; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cu -o "$tmp/$asset" "https://github.com/leanprover/lean4/releases/download/$tag/$asset"
got=sha256:$(sha256_file "$tmp/$asset")
[ "$got" = "$want" ] || { echo "$asset is $got, GitHub recorded $want" >&2; exit 1; }

zstd -dc "$tmp/$asset" | tar -xf - --strip-components=1 -C "$STAGE_DIR"
