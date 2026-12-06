#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
tar -xzf "$1" -C "$tmp" --strip-components=1
node -e '
const fs = require("fs");
WebAssembly.compile(fs.readFileSync(process.argv[1])).then((m) => {
  const ex = new Set(WebAssembly.Module.exports(m).map((x) => x.name));
  for (const want of ["JS_NewRuntime", "JS_NewContext", "JS_Eval", "malloc", "free"]) {
    if (!ex.has(want)) { console.error("missing export " + want); process.exit(1); }
  }
  console.log("verified qjs.wasm:", ex.size, "exports");
});' "$tmp/qjs.wasm"
