#!/usr/bin/env bash
set -euo pipefail
b=build-wasi
cmake -S . -B "$b" -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$WASI_SDK_PATH/share/cmake/wasi-sdk-p1.cmake" \
  -DCMAKE_BUILD_TYPE=Release \
  -DQJS_WASI_REACTOR=ON \
  -DQJS_BUILD_EXAMPLES=OFF
cmake --build "$b" --target qjs qjs_wasi --parallel
mkdir -p "$STAGE_DIR/include" "$STAGE_DIR/lib"
cp "$b/qjs.wasm" "$STAGE_DIR/qjs.wasm"
cp "$b/libqjs.a" "$STAGE_DIR/lib/"
cp quickjs.h quickjs-libc.h LICENSE "$STAGE_DIR/include/"
printf 'quickjs-ng %s\nwasi-sdk %s\n' "${VERSION#quickjs-}" "$WASI_SDK_TAG" > "$STAGE_DIR/VERSIONS"
