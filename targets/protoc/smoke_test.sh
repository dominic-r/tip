#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
tar -xzf "$1" -C "$tmp" --strip-components=1
"$tmp/bin/protoc" --version
test -f "$tmp/include/google/protobuf/timestamp.proto"
