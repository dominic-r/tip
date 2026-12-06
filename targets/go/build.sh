#!/usr/bin/env bash
# Build the Go toolchain from source (src/make.bash), cross-compile cmd when needed, and stage the pruned go/ tree.
set -euo pipefail
bootstrap="${GOROOT_BOOTSTRAP:-${GOROOT:-}}"
[ -n "$bootstrap" ] || { echo "GOROOT_BOOTSTRAP is not set" >&2; exit 1; }
export GOEXPERIMENT="${GOEXPERIMENT:-runtimesecret,runtimefreegc,mapsplitgroup,newinliner}"

if [ "$VERSION" = "go-dev" ]; then
  v=$(sed -n 's/^const Version = //p' src/internal/goversion/goversion.go)
  VERSION="go1.${v}.99-d5.dev"
fi
echo "$VERSION" > VERSION

(
  unset GOROOT
  export GOROOT_BOOTSTRAP="$bootstrap"
  export GOTOOLCHAIN=local
  cd src
  ./make.bash
)
bin/go version

export GOROOT="$PWD"
export PATH="$PWD/bin:$PATH"
export GOTOOLCHAIN=local

cross=
if [ "$PLATFORM_OS/$PLATFORM_ARCH" != "$(go env GOHOSTOS)/$(go env GOHOSTARCH)" ]; then
  cross=1
  (cd src && GOOS="$PLATFORM_OS" GOARCH="$PLATFORM_ARCH" CGO_ENABLED=0 go install cmd)
fi

cp -a ./. "$STAGE_DIR/"
rm -rf "$STAGE_DIR/.git"
if [ -n "$cross" ]; then
  mv "$STAGE_DIR/bin/${PLATFORM_OS}_${PLATFORM_ARCH}"/* "$STAGE_DIR/bin/"
fi
rm -rf "$STAGE_DIR/bin/"*_*
for d in "$STAGE_DIR"/pkg/tool/*; do
  [ "$(basename "$d")" = "${PLATFORM_OS}_${PLATFORM_ARCH}" ] || rm -rf "$d"
done
