#!/usr/bin/env bash
set -euo pipefail
CGO_ENABLED=0 GOOS="$PLATFORM_OS" GOARCH="$PLATFORM_ARCH" go build -trimpath \
  -ldflags "-s -w -X main.version=$VERSION" \
  -o "$STAGE_DIR/restic" ./cmd/restic
cp LICENSE* "$STAGE_DIR/"
