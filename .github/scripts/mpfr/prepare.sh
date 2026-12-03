#!/usr/bin/env bash
# build action's prepare step, run in the MPFR git tree at the release tag: fetch the release tarballs, which are
# what MPFR ships (the git tree needs autotools), and unpack them to mpfr-src and gmp-src
set -euo pipefail
v=${VERSION#mpfr-}
mpfr=${v%%-d5.*}
mirror=https://ftp.gnu.org/gnu

# fetch NAME URL MIRROR_URL: the upstream copy must be a real tarball and, when the GNU mirror has it, identical
fetch() {
  curl -fsSL --retry 3 -o "$1" "$2"
  tar -tf "$1" > /dev/null
  if curl -fsSL --retry 3 -o "$1.mirror" "$3" 2> /dev/null; then
    [ "$(sha256sum < "$1")" = "$(sha256sum < "$1.mirror")" ] || { echo "$1 differs from the GNU mirror" >&2; exit 1; }
  else
    echo "no GNU mirror copy of $1, using upstream only"
  fi
  rm -f "$1.mirror"
}

# the release page must list the version, so a changed URL scheme fails here and is not guessed around
curl -fsSL --retry 3 https://www.mpfr.org/mpfr-current/ | grep -q "mpfr-$mpfr.tar.xz"
fetch mpfr.tar.xz "https://www.mpfr.org/mpfr-$mpfr/mpfr-$mpfr.tar.xz" "$mirror/mpfr/mpfr-$mpfr.tar.xz"

gmp=$(curl -fsSL --retry 3 https://gmplib.org/download/gmp/ | grep -oE 'gmp-[0-9]+\.[0-9]+\.[0-9]+\.tar\.xz' | sort -uV | tail -1)
[ -n "$gmp" ]
fetch gmp.tar.xz "https://gmplib.org/download/gmp/$gmp" "$mirror/gmp/$gmp"

mkdir mpfr-src gmp-src
tar -xf mpfr.tar.xz -C mpfr-src --strip-components 1
tar -xf gmp.tar.xz -C gmp-src --strip-components 1
printf 'mpfr %s\ngmp %s\n' "$mpfr" "${gmp#gmp-}" | sed 's/\.tar\.xz//' > versions.txt
cat versions.txt
