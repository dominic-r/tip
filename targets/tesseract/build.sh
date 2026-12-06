#!/usr/bin/env bash
# Build upstream tesseract + pinned leptonica into a WASI preview 1 SIMD128 LSTM-only reactor module.
set -euo pipefail
deps=$(mktemp -d)
lept_src=$(mktemp -d)
trap 'rm -rf "$deps" "$lept_src"' EXIT

wasi_common_flags="-O3 -msimd128 -D_WASI_EMULATED_MMAN -D_WASI_EMULATED_PROCESS_CLOCKS -D_WASI_EMULATED_SIGNAL"
wasi_shim="$deps/wasi_shim.h"
cat > "$wasi_shim" <<'EOF'
#include <errno.h>
static inline int mkstemp(char *t) { (void)t; errno = ENOSYS; return -1; }
EOF
wasi_stubs="$deps/wasi_stubs.cpp"
cat > "$wasi_stubs" <<'EOF'
#include <errno.h>
extern "C" int system(const char *cmd) { (void)cmd; errno = ENOSYS; return -1; }
EOF

# Build pinned minimal leptonica (raw pixel buffers only; no external image codecs needed).
tar -xzf "$LEPTONICA_ARCHIVE" --strip-components=1 -C "$lept_src"
cmake -S "$lept_src" -B "$lept_src/build" -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$WASI_SDK_PATH/share/cmake/wasi-sdk-p1.cmake" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$deps" \
  -DCMAKE_C_FLAGS="$wasi_common_flags -DNO_CONSOLE_IO -include $wasi_shim" \
  -DSW_BUILD=OFF \
  -DBUILD_PROG=OFF \
  -DBUILD_SHARED_LIBS=OFF \
  -DENABLE_ZLIB=OFF \
  -DENABLE_PNG=OFF \
  -DENABLE_GIF=OFF \
  -DENABLE_JPEG=OFF \
  -DENABLE_TIFF=OFF \
  -DENABLE_WEBP=OFF \
  -DENABLE_OPENJPEG=OFF
cmake --build "$lept_src/build" --parallel
cmake --install "$lept_src/build"

# Build tesseract LSTM-only static library with WASI SIMD128 and no exceptions.
# 1. dropout.cpp has the sole training-only throw in libtesseract; abort instead so wazero needs no Wasm EH.
# 2. svutil.cpp puts POSIX socket headers (<netdb.h>) above its `#ifndef GRAPHICS_DISABLED` guard even though
#    the entire body is guarded out when GRAPHICS_DISABLED is on.
python3 -c '
import pathlib, re
p = pathlib.Path("src/lstm/dropout.cpp")
s = p.read_text()
s = re.sub(r"throw\s+std::invalid_argument\([^;]*\);", "std::abort();", s, flags=re.S)
p.write_text("#include <cstdlib>\n" + s)
pathlib.Path("src/viewer/svutil.cpp").write_text("// ScrollView disabled for WASI.\n")
'

b=build-wasi
cmake -S . -B "$b" -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$WASI_SDK_PATH/share/cmake/wasi-sdk-p1.cmake" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_PREFIX_PATH="$deps" \
  -DCMAKE_CXX_FLAGS="$wasi_common_flags -fno-exceptions" \
  -DCMAKE_C_FLAGS="$wasi_common_flags" \
  -DLEPT_TIFF_RESULT=1 \
  -DLEPT_TIFF_RESULT__TRYRUN_OUTPUT="" \
  -DGRAPHICS_DISABLED=ON \
  -DDISABLED_LEGACY_ENGINE=ON \
  -DBUILD_TRAINING_TOOLS=OFF \
  -DBUILD_TESTS=OFF \
  -DENABLE_OPENCL=OFF \
  -DOPENMP_BUILD=OFF \
  -DDISABLE_CURL=ON \
  -DDISABLE_ARCHIVE=ON \
  -DDISABLE_TIFF=ON \
  -DBUILD_SHARED_LIBS=OFF \
  -DENABLE_NATIVE=OFF \
  -DENABLE_PRECOMPILED_HEADERS=OFF \
  -DUSE_SYSTEM_ICU=OFF \
  -DINSTALL_CONFIGS=OFF \
  -DFAST_FLOAT=ON
cmake --build "$b" --target libtesseract --parallel

mkdir -p "$STAGE_DIR/include/tesseract"
"$WASI_SDK_PATH/bin/clang++" \
  --target=wasm32-wasip1 \
  --sysroot="$WASI_SDK_PATH/share/wasi-sysroot" \
  -mexec-model=reactor -msimd128 -fno-exceptions -O3 \
  -Wl,--strip-debug \
  -Wl,--export=_initialize \
  -Wl,--export=malloc \
  -Wl,--export=free \
  -Wl,--export=TessVersion \
  -Wl,--export=TessBaseAPICreate \
  -Wl,--export=TessBaseAPIInit3 \
  -Wl,--export=TessBaseAPISetImage \
  -Wl,--export=TessBaseAPISetPageSegMode \
  -Wl,--export=TessBaseAPISetSourceResolution \
  -Wl,--export=TessBaseAPISetVariable \
  -Wl,--export=TessBaseAPIGetUTF8Text \
  -Wl,--export=TessDeleteText \
  -Wl,--export=TessBaseAPIClear \
  -Wl,--export=TessBaseAPIEnd \
  -Wl,--export=TessBaseAPIDelete \
  -o "$STAGE_DIR/tesseract.wasm" \
  "$wasi_stubs" \
  "$b/libtesseract.a" \
  "$deps/lib/libleptonica.a" \
  -lwasi-emulated-mman -lwasi-emulated-process-clocks -lwasi-emulated-signal

cp include/tesseract/capi.h LICENSE "$STAGE_DIR/include/tesseract/"
cp LICENSE "$STAGE_DIR/"
printf 'tesseract %s\nleptonica %s\nwasi-sdk %s\n' "${VERSION#tesseract-}" "$LEPTONICA_VERSION" "$WASI_SDK_TAG" > "$STAGE_DIR/VERSIONS"
