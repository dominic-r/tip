#!/usr/bin/env bash
# build action's pack step, run in the go-pmtiles tree: the pmtiles CLI for $PLATFORM_OS/$PLATFORM_ARCH into $OUT
set -euo pipefail
n=$(basename "$OUT" .tar.gz)
stage=$(mktemp -d)
mkdir "$stage/$n"
CGO_ENABLED=0 GOOS=$PLATFORM_OS GOARCH=$PLATFORM_ARCH go build -trimpath \
  -ldflags "-s -w -X main.version=$VERSION -X main.commit=$(git rev-parse HEAD) -X main.date=$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  -o "$stage/$n/pmtiles" .
cp LICENSE* "$stage/$n/"
tar -C "$stage" -czf "$OUT" "$n"
