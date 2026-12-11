#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
tar -xzf "$1" -C "$tmp" --strip-components=1
test -f "$tmp/lib/libsqlite3.a"
test -f "$tmp/include/sqlite3.h"
[ "$("$tmp/bin/sqlite3" :memory: 'select sqlite_version();')" = "$(cat "$tmp/VERSION")" ]
"$tmp/bin/sqlite3" :memory: "create virtual table t using fts5(x); insert into t values ('tip'); select count(*) from t where t match 'tip';" | grep -qx 1
