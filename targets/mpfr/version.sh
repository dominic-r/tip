#!/usr/bin/env bash
# resolve the newest MPFR release from mpfr.org, falling back to the GNU mirror when mpfr.org is unreachable,
# and print outputs for GITHUB_OUTPUT; needs GH_TOKEN and GITHUB_REPOSITORY
set -euo pipefail
cu() { curl -fsSL --connect-timeout 20 --retry 4 --retry-all-errors "$@"; }
list() { LC_ALL=C grep -aoE 'mpfr-[0-9]+\.[0-9]+\.[0-9]+\.tar\.xz' | sort -uV | tail -1; }

# when mpfr.org answers, read the release version from it so a changed URL scheme fails instead of silently falling back
if ! page=$(cu https://www.mpfr.org/mpfr-current/ 2> /dev/null); then
  echo "mpfr.org unreachable, listing the GNU mirror" >&2
  page=$(cu https://ftp.gnu.org/gnu/mpfr/)
fi
tarball=$(list <<< "$page" || true)

mpfr=${tarball#mpfr-}
mpfr=${mpfr%.tar.xz}
[[ $mpfr =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "upstream gave the version '$mpfr'" >&2; exit 1; }

date=$(date -u +%Y%m%d)
base=mpfr-$mpfr-d5.$date
n=$(gh api "repos/$GITHUB_REPOSITORY/git/matching-refs/tags/$base." --jq length)
version=$base.$((n + 1))
[[ $version =~ ^[A-Za-z0-9._-]+$ ]] || { echo "the stamp gave the version '$version'" >&2; exit 1; }

echo "mpfr=$mpfr"
echo "version=$version"
echo "tag=$version"
