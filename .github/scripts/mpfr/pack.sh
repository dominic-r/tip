#!/usr/bin/env bash
# build action's pack step, run in the MPFR tree after prepare.sh: static libgmp and libmpfr plus headers into $OUT
set -euo pipefail
src=$PWD
n=$(basename "$OUT" .tar.gz)
stage=$(mktemp -d)
prefix=$stage/$n
work=$(mktemp -d)
jobs=$(getconf _NPROCESSORS_ONLN)

native=
host=()
cc=(cc)
fat=()
case $PLATFORM_ARCH in
  amd64) want=x86_64; fat=(--enable-fat) ;;
  arm64) want=arm64 ;;
esac
[ "$(uname -m | sed s/aarch64/arm64/)" != "$want" ] || native=1
if [ -z "$native" ]; then
  # only darwin/amd64 from an arm runner
  cc=(cc -arch x86_64)
  host=(--host=x86_64-apple-darwin --build=aarch64-apple-darwin)
fi

mkdir "$work/gmp" "$work/mpfr"
(
  cd "$work/gmp"
  CC="${cc[*]}" "$src/gmp-src/configure" ${host[@]+"${host[@]}"} ${fat[@]+"${fat[@]}"} --prefix="$prefix" --disable-shared --enable-static --with-pic
  make -j"$jobs"
  make install
)
(
  cd "$work/mpfr"
  CC="${cc[*]}" "$src/mpfr-src/configure" ${host[@]+"${host[@]}"} --prefix="$prefix" --with-gmp="$prefix" --disable-shared --enable-static --with-pic
  make -j"$jobs"
  [ -z "$native" ] || make -j"$jobs" check
  make install
)

rm -rf "$prefix/share" "$prefix"/lib/*.la
cp "$src/versions.txt" "$prefix/versions.txt"
cp "$src/gmp-src/COPYING.LESSERv3" "$src/mpfr-src/COPYING.LESSER" "$prefix/"
tar -C "$stage" -czf "$OUT" "$n"
