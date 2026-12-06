#!/usr/bin/env bash
set -euo pipefail
CGO_ENABLED=0 GOOS="$PLATFORM_OS" GOARCH="$PLATFORM_ARCH" go build -trimpath \
  -ldflags "-s -w" \
  -o "$STAGE_DIR/headscale" ./cmd/headscale
cp LICENSE* "$STAGE_DIR/"
