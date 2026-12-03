#!/usr/bin/env bash
# build action's pack step, run in the quickjs-ng tree: the WASI preview 1 reactor qjs.wasm, libqjs.a and headers into $OUT.
# Default flags only: the fric rule sandbox (wazero) will need them tuned, see D5-23264.
set -euo pipefail
n=$(basename "$OUT" .tar.gz)
stage=$(mktemp -d)
b=build-wasi
cmake -S . -B "$b" -DCMAKE_TOOLCHAIN_FILE="$WASI_SDK_PATH/share/cmake/wasi-sdk-p1.cmake" \
  -DCMAKE_BUILD_TYPE=Release -DQJS_WASI_REACTOR=ON -DQJS_BUILD_EXAMPLES=OFF
cmake --build "$b" --target qjs qjs_wasi --parallel
mkdir -p "$stage/$n/include" "$stage/$n/lib"
cp "$b/qjs.wasm" "$stage/$n/qjs.wasm"
cp "$b/libqjs.a" "$stage/$n/lib/"
cp quickjs.h quickjs-libc.h LICENSE "$stage/$n/include/"
# the module must compile and export the engine API
node -e '
const fs = require("fs");
WebAssembly.compile(fs.readFileSync(process.argv[1])).then((m) => {
  const e = WebAssembly.Module.exports(m).map((x) => x.name);
  for (const want of ["JS_NewRuntime", "JS_NewContext", "JS_Eval", "malloc", "free"]) {
    if (!e.includes(want)) { console.error("missing export " + want); process.exit(1); }
  }
  console.log(e.length + " exports");
});' "$stage/$n/qjs.wasm"
printf 'quickjs-ng %s\nwasi-sdk %s\n' "${VERSION#quickjs-}" "$WASI_SDK_TAG" > "$stage/$n/VERSIONS"
tar -C "$stage" -czf "$OUT" "$n"
