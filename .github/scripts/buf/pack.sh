#!/usr/bin/env bash
# build action's pack step, run in the buf tree: the buf CLI for $PLATFORM_OS/$PLATFORM_ARCH into $OUT
set -euo pipefail
n=$(basename "$OUT" .tar.gz)
stage=$(mktemp -d)
mkdir "$stage/$n"
CGO_ENABLED=0 GOOS=$PLATFORM_OS GOARCH=$PLATFORM_ARCH go build -trimpath \
  -ldflags "-s -w" \
  -o "$stage/$n/buf" ./cmd/buf
cp LICENSE* "$stage/$n/"
tar -C "$stage" -czf "$OUT" "$n"
