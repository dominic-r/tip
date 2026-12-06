#!/usr/bin/env bash
set -euo pipefail
CGO_ENABLED=0 GOOS="$PLATFORM_OS" GOARCH="$PLATFORM_ARCH" go build -trimpath \
  -ldflags "-s -w -X main.version=$VERSION -X main.commit=$UPSTREAM_SHA" \
  -o "$STAGE_DIR/pmtiles" .
cp LICENSE* "$STAGE_DIR/"
