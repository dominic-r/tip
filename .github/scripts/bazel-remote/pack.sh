#!/usr/bin/env bash
# build action's pack step, run in the bazel-remote tree: the bazel-remote binary for $PLATFORM_OS/$PLATFORM_ARCH into $OUT
set -euo pipefail
n=$(basename "$OUT" .tar.gz)
stage=$(mktemp -d)
mkdir "$stage/$n"
CGO_ENABLED=0 GOOS=$PLATFORM_OS GOARCH=$PLATFORM_ARCH go build -trimpath \
  -ldflags "-s -w -X main.gitCommit=$(git rev-parse HEAD)" \
  -o "$stage/$n/bazel-remote" .
cp LICENSE* "$stage/$n/"
tar -C "$stage" -czf "$OUT" "$n"
