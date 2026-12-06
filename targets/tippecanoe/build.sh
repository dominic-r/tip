#!/usr/bin/env bash
set -euo pipefail
if [ "$PLATFORM_OS" = darwin ] && [ "$PLATFORM_ARCH" = amd64 ]; then
  export CFLAGS="-arch x86_64" CXXFLAGS="-arch x86_64" LDFLAGS="-arch x86_64"
fi
make -j"$(getconf _NPROCESSORS_ONLN)" PREFIX="$STAGE_DIR" install
cp LICENSE.md "$STAGE_DIR/"
