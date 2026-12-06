#!/usr/bin/env bash
# build action's pack step, run in the protobuf tree: bin/protoc and well-known include/google/protobuf/*.proto into $OUT
set -euo pipefail
n=$(basename "$OUT" .tar.gz)
stage=$(mktemp -d)
prefix=$(mktemp -d)
b="build-$PLATFORM_OS-$PLATFORM_ARCH"
rm -rf "$b"

cmake_args=(
  -S . -B "$b" -G Ninja
  -DCMAKE_BUILD_TYPE=Release
  -DCMAKE_INSTALL_PREFIX="$prefix"
  -Dprotobuf_BUILD_TESTS=OFF
  -Dprotobuf_BUILD_CONFORMANCE=OFF
  -Dprotobuf_BUILD_EXAMPLES=OFF
  -Dprotobuf_BUILD_PROTOC_BINARIES=ON
  -Dprotobuf_BUILD_LIBUPB=OFF
  -Dprotobuf_ABSL_PROVIDER=module
  -Dprotobuf_FORCE_FETCH_DEPENDENCIES=ON
  -DBUILD_SHARED_LIBS=OFF
  -Dprotobuf_WITH_ZLIB=OFF
)
if [ "$PLATFORM_OS" = darwin ]; then
  if [ "$PLATFORM_ARCH" = amd64 ]; then
    cmake_args+=(-DCMAKE_OSX_ARCHITECTURES=x86_64)
  else
    cmake_args+=(-DCMAKE_OSX_ARCHITECTURES=arm64)
  fi
fi

cmake "${cmake_args[@]}"
cmake --build "$b" --target protoc --parallel

mkdir -p "$stage/$n/bin" "$stage/$n/include/google/protobuf"
# dereference protoc symlink if cmake created protoc-<ver>
cp -L "$b/protoc" "$stage/$n/bin/protoc"
strip "$stage/$n/bin/protoc" 2>/dev/null || true
# well-known .proto definitions
(cd src && find google/protobuf -name '*.proto' ! -name '*test*' ! -name '*unittest*' -exec cp --parents {} "$stage/$n/include/" \;) 2>/dev/null || \
  (cd src && find google/protobuf -name '*.proto' ! -name '*test*' ! -name '*unittest*' | while read -r f; do mkdir -p "$stage/$n/include/$(dirname "$f")"; cp "$f" "$stage/$n/include/$f"; done)
cp LICENSE "$stage/$n/"

host_arch=$(uname -m)
if [ "$PLATFORM_OS" = linux ] || { [ "$PLATFORM_OS" = darwin ] && [ "$PLATFORM_ARCH" = arm64 ] && [ "$host_arch" = arm64 ]; }; then
  "$stage/$n/bin/protoc" --version
fi
tar -C "$stage" -czf "$OUT" "$n"
