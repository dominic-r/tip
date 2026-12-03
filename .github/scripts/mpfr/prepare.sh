#!/usr/bin/env bash
# build action's prepare step, run in the MPFR git tree at the release tag: fetch the release tarballs, which are
# what MPFR ships (the git tree needs autotools), and unpack them to mpfr-src and gmp-src
set -euo pipefail
v=${VERSION#mpfr-}
mpfr=${v%%-d5.*}
mirror=https://ftp.gnu.org/gnu

cu() { curl -fsSL --connect-timeout 20 --retry 4 --retry-all-errors "$@"; }

# fetch NAME URL MIRROR_URL: the upstream copy must be a real tarball and, when the GNU mirror has it, identical.
# gmplib.org is sometimes unreachable from a runner, so the GNU mirror then stands in for it.
fetch() {
  local have_up= have_mirror=
  cu -o "$1" "$2" 2> /dev/null && have_up=1 || true
  cu -o "$1.mirror" "$3" 2> /dev/null && have_mirror=1 || true
  if [ -n "$have_up" ] && [ -n "$have_mirror" ]; then
    [ "$(sha256sum < "$1")" = "$(sha256sum < "$1.mirror")" ] || { echo "$1 differs from the GNU mirror" >&2; exit 1; }
  elif [ -n "$have_mirror" ]; then
    echo "upstream unreachable, using the GNU mirror copy of $1"
    mv "$1.mirror" "$1"
  elif [ -z "$have_up" ]; then
    echo "cannot fetch $1 from upstream or the GNU mirror" >&2
    exit 1
  fi
  tar -tf "$1" > /dev/null
  rm -f "$1.mirror"
}

# when mpfr.org answers, its release page must list the version, so a changed URL scheme fails here and is not guessed
# around; when it does not answer, the GNU mirror stands in
if page=$(cu https://www.mpfr.org/mpfr-current/ 2> /dev/null); then
  grep -q "mpfr-$mpfr.tar.xz" <<< "$page"
else
  echo "mpfr.org unreachable"
fi
fetch mpfr.tar.xz "https://www.mpfr.org/mpfr-$mpfr/mpfr-$mpfr.tar.xz" "$mirror/mpfr/mpfr-$mpfr.tar.xz"

list() { grep -oE 'gmp-[0-9]+\.[0-9]+\.[0-9]+\.tar\.xz' | sort -uV | tail -1; }
gmp=$(cu https://gmplib.org/download/gmp/ 2> /dev/null | list || true)
[ -n "$gmp" ] || gmp=$(cu "$mirror/gmp/" | list)
[ -n "$gmp" ]
fetch gmp.tar.xz "https://gmplib.org/download/gmp/$gmp" "$mirror/gmp/$gmp"

mkdir mpfr-src gmp-src
tar -xf mpfr.tar.xz -C mpfr-src --strip-components 1
tar -xf gmp.tar.xz -C gmp-src --strip-components 1
printf 'mpfr %s\ngmp %s\n' "$mpfr" "${gmp#gmp-}" | sed 's/\.tar\.xz//' > versions.txt
cat versions.txt
