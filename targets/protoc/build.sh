#!/usr/bin/env bash
set -euo pipefail
prefix=$(mktemp -d)
trap 'rm -rf "$prefix"' EXIT
b="build-$PLATFORM_OS-$PLATFORM_ARCH"

cmake_args=(
  -S . -B "$b" -G Ninja
  -DCMAKE_BUILD_TYPE=Release
  # Abseil 20250814+ refuses compilers that default to C++ < 17, and Apple Clang still defaults to gnu++98
  -DCMAKE_CXX_STANDARD=17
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

mkdir -p "$STAGE_DIR/bin" "$STAGE_DIR/include/google/protobuf"
cp -L "$b/protoc" "$STAGE_DIR/bin/protoc"
strip "$STAGE_DIR/bin/protoc" 2>/dev/null || true
(cd src && find google/protobuf -name '*.proto' ! -name '*test*' ! -name '*unittest*' | while read -r f; do
  mkdir -p "$STAGE_DIR/include/$(dirname "$f")"
  cp "$f" "$STAGE_DIR/include/$f"
done)
cp LICENSE "$STAGE_DIR/"
