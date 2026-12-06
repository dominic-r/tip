#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
tar -xzf "$1" -C "$tmp" --strip-components=1
node -e '
const fs = require("fs");
WebAssembly.compile(fs.readFileSync(process.argv[1])).then((m) => {
  const imports = WebAssembly.Module.imports(m);
  const badMod = imports.filter((i) => i.module !== "wasi_snapshot_preview1");
  if (badMod.length > 0) {
    console.error("unexpected non-WASI imports:", badMod);
    process.exit(1);
  }
  const ex = new Set(WebAssembly.Module.exports(m).map((x) => x.name));
  for (const want of [
    "_initialize", "memory", "malloc", "free",
    "TessVersion", "TessBaseAPICreate", "TessBaseAPIInit3",
    "TessBaseAPISetImage", "TessBaseAPISetPageSegMode",
    "TessBaseAPISetSourceResolution", "TessBaseAPISetVariable",
    "TessBaseAPIGetUTF8Text", "TessDeleteText",
    "TessBaseAPIClear", "TessBaseAPIEnd", "TessBaseAPIDelete",
  ]) {
    if (!ex.has(want)) { console.error("missing export " + want); process.exit(1); }
  }
  console.log("verified tesseract.wasm:", ex.size, "exports,", imports.length, "WASI imports");
});' "$tmp/tesseract.wasm"
