#!/usr/bin/env bash
# build action's pack step, run in the tippecanoe tree: the tippecanoe tools for $PLATFORM_OS/$PLATFORM_ARCH into $OUT.
# They link the system sqlite3 and zlib dynamically.
set -euo pipefail
n=$(basename "$OUT" .tar.gz)
stage=$(mktemp -d)
if [ "$PLATFORM_OS" = darwin ] && [ "$PLATFORM_ARCH" = amd64 ]; then
  export CFLAGS="-arch x86_64" CXXFLAGS="-arch x86_64" LDFLAGS="-arch x86_64"
fi
git clean -fdxq # make clean misses clipper2 objects, which would carry the other arch
make -j"$(getconf _NPROCESSORS_ONLN)" PREFIX="$stage/$n" install
cp LICENSE.md "$stage/$n/"
tar -C "$stage" -czf "$OUT" "$n"
