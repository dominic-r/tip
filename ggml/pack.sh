#!/usr/bin/env bash
# build action's pack step, run in the llama.cpp tree: libllama and libggml (shared) plus headers into $OUT
set -euo pipefail
args=(-DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=ON -DGGML_NATIVE=OFF
  -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF -DLLAMA_BUILD_SERVER=OFF -DLLAMA_CURL=OFF
  -DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache)
case $PLATFORM_ARCH in
  amd64) args+=(-DGGML_AVX2=ON -DGGML_FMA=ON -DGGML_F16C=ON) ;;
esac
if [ "$PLATFORM_OS" = darwin ]; then
  if [ "$PLATFORM_ARCH" = arm64 ]; then
    args+=(-DCMAKE_OSX_ARCHITECTURES=arm64 -DGGML_METAL=ON -DGGML_METAL_EMBED_LIBRARY=ON)
  else
    args+=(-DCMAKE_OSX_ARCHITECTURES=x86_64 -DGGML_METAL=OFF)
  fi
fi
[ "${CUDA:-}" = 1 ] && args+=(-DGGML_CUDA=ON "-DCMAKE_CUDA_ARCHITECTURES=75;80;86;89;90")
export CCACHE_DIR=$HOME/.ccache CCACHE_MAXSIZE=2G
cmake -S . -B "build-$PLATFORM_OS-$PLATFORM_ARCH" "${args[@]}"
cmake --build "build-$PLATFORM_OS-$PLATFORM_ARCH" --parallel
n=$(basename "$OUT" .tar.gz)
stage=$(mktemp -d)
cmake --install "build-$PLATFORM_OS-$PLATFORM_ARCH" --prefix "$stage/$n"
tar -C "$stage" -czf "$OUT" "$n"
