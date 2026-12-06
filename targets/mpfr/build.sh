#!/usr/bin/env bash
# Fetch verified MPFR and GMP release tarballs and build static libgmp + libmpfr with headers into $STAGE_DIR.
set -euo pipefail
mirror=https://ftp.gnu.org/gnu
cu() { curl -fsSL --connect-timeout 20 --retry 4 --retry-all-errors "$@"; }
sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

if [ "$VERSION" = "mpfr-dev" ]; then
  page=$(cu https://www.mpfr.org/mpfr-current/ 2>/dev/null || cu "$mirror/mpfr/")
  mpfr=$(LC_ALL=C grep -aoE 'mpfr-[0-9]+\.[0-9]+\.[0-9]+\.tar\.xz' <<< "$page" | sort -uV | tail -1 | sed 's/^mpfr-//; s/\.tar\.xz$//')
else
  v=${VERSION#mpfr-}
  mpfr=${v%%-d5.*}
fi

fetch() {
  local have_up= have_mirror=
  cu -o "$1" "$2" 2>/dev/null && have_up=1 || true
  cu -o "$1.mirror" "$3" 2>/dev/null && have_mirror=1 || true
  if [ -n "$have_up" ] && [ -n "$have_mirror" ]; then
    [ "$(sha256_file "$1")" = "$(sha256_file "$1.mirror")" ] || { echo "$1 differs from the GNU mirror" >&2; exit 1; }
  elif [ -n "$have_mirror" ]; then
    echo "upstream unreachable, using the GNU mirror copy of $1"
    mv "$1.mirror" "$1"
  elif [ -z "$have_up" ]; then
    echo "cannot fetch $1 from upstream or the GNU mirror" >&2
    exit 1
  fi
  tar -tf "$1" >/dev/null
  rm -f "$1.mirror"
}

if page=$(cu https://www.mpfr.org/mpfr-current/ 2>/dev/null); then
  LC_ALL=C grep -aqF "mpfr-$mpfr.tar.xz" <<< "$page"
else
  echo "mpfr.org unreachable"
fi
fetch mpfr.tar.xz "https://www.mpfr.org/mpfr-$mpfr/mpfr-$mpfr.tar.xz" "$mirror/mpfr/mpfr-$mpfr.tar.xz"

list_gmp() { LC_ALL=C grep -aoE 'gmp-[0-9]+\.[0-9]+\.[0-9]+\.tar\.xz' | sort -uV | tail -1; }
gmp=$(cu https://gmplib.org/download/gmp/ 2>/dev/null | list_gmp || true)
[ -n "$gmp" ] || gmp=$(cu "$mirror/gmp/" | list_gmp)
[ -n "$gmp" ]
fetch gmp.tar.xz "https://gmplib.org/download/gmp/$gmp" "$mirror/gmp/$gmp"

mkdir mpfr-src gmp-src
tar -xf mpfr.tar.xz -C mpfr-src --strip-components 1
tar -xf gmp.tar.xz -C gmp-src --strip-components 1
printf 'mpfr %s\ngmp %s\n' "$mpfr" "${gmp#gmp-}" | sed 's/\.tar\.xz//' > versions.txt

src=$PWD
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
jobs=$(getconf _NPROCESSORS_ONLN)

native=
host=()
# GMP 6.3.0's configure uses K&R-style prototypes (`void g(){}`) that GCC 15 rejects under C23.
cc=(cc -std=gnu17)
fat=()
case "$PLATFORM_ARCH" in
  amd64) want=x86_64; fat=(--enable-fat) ;;
  arm64) want=arm64 ;;
esac
[ "$(uname -m | sed s/aarch64/arm64/)" != "$want" ] || native=1
if [ -z "$native" ]; then
  cc=(cc -std=gnu17 -arch x86_64)
  host=(--host=x86_64-apple-darwin --build=aarch64-apple-darwin)
fi

mkdir "$work/gmp" "$work/mpfr"
(
  cd "$work/gmp"
  CC="${cc[*]}" "$src/gmp-src/configure" ${host[@]+"${host[@]}"} ${fat[@]+"${fat[@]}"} --prefix="$STAGE_DIR" --disable-shared --enable-static --with-pic
  make -j"$jobs"
  make install
)
(
  cd "$work/mpfr"
  CC="${cc[*]}" "$src/mpfr-src/configure" ${host[@]+"${host[@]}"} --prefix="$STAGE_DIR" --with-gmp="$STAGE_DIR" --disable-shared --enable-static --with-pic
  make -j"$jobs"
  [ -z "$native" ] || make -j"$jobs" check
  make install
)

rm -rf "$STAGE_DIR/share" "$STAGE_DIR"/lib/*.la
cp "$src/versions.txt" "$STAGE_DIR/versions.txt"
cp "$src/gmp-src/COPYING.LESSERv3" "$src/mpfr-src/COPYING.LESSER" "$STAGE_DIR/"
