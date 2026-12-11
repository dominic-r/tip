#!/usr/bin/env bash
# Build the sqlite release named by $VERSION (the newest one for a local build) into $STAGE_DIR: a static
# libsqlite3, its headers and the sqlite3 shell. The tarball must match the SHA3-256 sqlite.org's download page lists.
set -euo pipefail
cu() { curl -fsSL --connect-timeout 20 --retry 4 --retry-all-errors "$@"; }
want='[0-9]+\.[0-9]+\.[0-9]+'
if [ "$VERSION" != sqlite-dev ]; then
  want=${VERSION#sqlite-}
  want=${want%%-d5.*}
  want=${want//./\\.}
fi
line=$(cu https://www.sqlite.org/download.html |
  grep -oE "PRODUCT,$want,[0-9]{4}/sqlite-autoconf-[0-9]+\.tar\.gz,[0-9]+,[0-9a-f]{64}" | head -1)
[ -n "$line" ] || { echo "sqlite.org no longer lists the autoconf tarball for $VERSION" >&2; exit 1; }
IFS=, read -r _ sqlite path _ sha3 <<< "$line"

cu -o sqlite.tar.gz "https://www.sqlite.org/$path"
got=$(python3 -c 'import hashlib, sys; print(hashlib.sha3_256(open(sys.argv[1], "rb").read()).hexdigest())' sqlite.tar.gz)
[ "$got" = "$sha3" ] || { echo "$path has SHA3-256 $got, sqlite.org lists $sha3" >&2; exit 1; }
mkdir src
tar -xzf sqlite.tar.gz -C src --strip-components=1
cd src

# autosetup wants a prefixed cross compiler for --host, so build x86_64 on the arm64 runner through -arch instead
[ "$PLATFORM_OS/$PLATFORM_ARCH" != darwin/amd64 ] || export CC="cc -arch x86_64"
./configure --prefix="$STAGE_DIR" --disable-shared --disable-load-extension --disable-readline --all
make -j"$(getconf _NPROCESSORS_ONLN)"
make install
rm -rf "$STAGE_DIR/share" "$STAGE_DIR/lib/pkgconfig"
echo "$sqlite" > "$STAGE_DIR/VERSION"
# sqlite is public domain; ship the dedication from the top of sqlite3.c
awk '/author disclaims/ { p = 1 } p { print } p && /^\*{20,}/ { exit }' sqlite3.c > "$STAGE_DIR/LICENSE"
