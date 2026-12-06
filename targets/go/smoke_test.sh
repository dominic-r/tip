#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
tar -xzf "$1" -C "$tmp"
test -f "$tmp/go/VERSION"
"$tmp/go/bin/go" version
"$tmp/go/bin/go" env GOEXPERIMENT
