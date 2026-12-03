#!/usr/bin/env bash
# install the newest wasi-sdk for a linux/amd64 runner and export WASI_SDK_PATH
set -euo pipefail
tag=$(curl -fsSLI -o /dev/null -w '%{url_effective}' https://github.com/WebAssembly/wasi-sdk/releases/latest | sed 's#.*/##')
case $tag in wasi-sdk-[0-9]*) ;; *) echo "unexpected wasi-sdk release $tag" >&2; exit 1 ;; esac
ver=${tag#wasi-sdk-}
dir=$RUNNER_TEMP/wasi-sdk
mkdir -p "$dir"
curl -fsSL --retry 3 "https://github.com/WebAssembly/wasi-sdk/releases/download/$tag/wasi-sdk-$ver.0-x86_64-linux.tar.gz" | tar -xz -C "$dir" --strip-components 1
test -f "$dir/share/cmake/wasi-sdk-p1.cmake"
echo "WASI_SDK_PATH=$dir" >> "$GITHUB_ENV"
echo "WASI_SDK_TAG=$tag" >> "$GITHUB_ENV"
