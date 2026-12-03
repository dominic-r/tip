#!/usr/bin/env bash
# build action's pack step, run in the lean4 tree: stage1 of the release preset, installed and packed into $OUT
set -euo pipefail
export CCACHE_DIR=$HOME/.ccache CCACHE_MAXSIZE=2G LAKE_CACHE_DIR=
export CC=clang CXX=clang++
cmake --preset release -B build \
  -DCHECK_OLEAN_VERSION=ON -DLEAN_VERSION_IS_RELEASE=1 -DLEAN_INSTALL_PREFIX="$PWD" \
  -DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache
make -C build stage1-configure -j"$(nproc)"
make -C build stage1 -j"$(nproc)"
make -C build/stage1 install
dir=$(echo lean-*-*)
"$dir/bin/lean" --version
tar -cf - "$dir" | gzip -6 > "$OUT"
