#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
tar -xzf "$1" -C "$tmp" --strip-components=1
test -f "$tmp/lib/libmpfr.a"
test -f "$tmp/lib/libgmp.a"
test -f "$tmp/include/mpfr.h"
cat "$tmp/versions.txt"
