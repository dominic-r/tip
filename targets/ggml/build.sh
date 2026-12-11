#!/usr/bin/env bash
set -euo pipefail
args=(
  -G Ninja
  -DCMAKE_BUILD_TYPE=Release
  -DBUILD_SHARED_LIBS=ON
  -DGGML_NATIVE=OFF
  -DLLAMA_BUILD_TESTS=OFF
  -DLLAMA_BUILD_EXAMPLES=OFF
  -DLLAMA_BUILD_SERVER=OFF
  -DLLAMA_BUILD_APP=OFF
  -DLLAMA_BUILD_TOOLS=OFF
  -DLLAMA_BUILD_COMMON=OFF
  -DLLAMA_CURL=OFF
  -DCMAKE_CXX_STANDARD=17
  # zig ships no OpenMP runtime, and libgomp would be one more library every consumer must install
  -DGGML_OPENMP=OFF
)
case "$PLATFORM_ARCH" in
  amd64) args+=(-DGGML_AVX2=ON -DGGML_FMA=ON -DGGML_F16C=ON) ;;
esac
if [ "$PLATFORM_OS" = darwin ]; then
  if [ "$PLATFORM_ARCH" = arm64 ]; then
    args+=(-DCMAKE_OSX_ARCHITECTURES=arm64 -DGGML_METAL=ON -DGGML_METAL_EMBED_LIBRARY=ON)
  else
    args+=(-DCMAKE_OSX_ARCHITECTURES=x86_64 -DGGML_METAL=OFF)
  fi
fi
b="build-$PLATFORM_OS-$PLATFORM_ARCH"
cmake -S . -B "$b" "${args[@]}"
cmake --build "$b" --parallel
cmake --install "$b" --prefix "$STAGE_DIR"
