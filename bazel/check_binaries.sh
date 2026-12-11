#!/usr/bin/env bash
# Fail when a staged file was not built the way bazel/toolchains.bzl pins it. Run by the _tip_stage wrapper after
# build.sh for tip_package(pinned_cc = ...) targets, with the environment from @tip_cc//:env.sh.
#
# Linux, pinned_cc = "all": every ELF file and archive member may carry only $TIP_CC_CHECK_COMMENT (and LLD's linker
# line) in .comment, and each file must carry it at least once; executables and shared libraries may need no glibc
# above $TIP_CC_CHECK_GLIBC and no shared library outside glibc's own and the files shipped beside them.
# Mach-O files and archive members, under either value, must have minos $TIP_CC_CHECK_MINOS.
set -euo pipefail
stage=${1:?usage: check_binaries.sh STAGE_DIR}

# ELF files are checked only once zig builds them (pinned_cc = "all"); Mach-O files under either value.
elf=0
[ "${TIP_PINNED_CC:-}" = all ] && elf=1

failed=0
fail() {
  echo "check_binaries: ${1#"$stage"/}: $2" >&2
  failed=1
}

magic() { od -An -tx1 -N8 "$1" 2>/dev/null | tr -d ' \n'; }

glibc_ok() { [ "$(printf '%s\n%s\n' "$1" "$TIP_CC_CHECK_GLIBC" | sort -V | tail -1)" = "$TIP_CC_CHECK_GLIBC" ]; }

shipped=" $(find "$stage" \( -type f -o -type l \) -exec basename {} \; | tr '\n' ' ') "
allowed=" libc.so.6 libm.so.6 libpthread.so.0 libdl.so.2 librt.so.1 ld-linux-x86-64.so.2 ld-linux-aarch64.so.1 "

check_elf_comments() {
  local f=$1 seen=0 line
  while IFS= read -r line; do
    case "$line" in
      "$TIP_CC_CHECK_COMMENT") seen=1 ;;
      "Linker: LLD "*) ;;
      *) fail "$f" "built by '$line', not '$TIP_CC_CHECK_COMMENT'" ;;
    esac
  done < <(readelf -W -p .comment "$f" 2>/dev/null | sed -n 's/^ *\[ *[0-9a-f]*\] *//p' | sed 's/ *$//' | sort -u)
  [ "$seen" = 1 ] || fail "$f" "no object carries '$TIP_CC_CHECK_COMMENT'"
}

check_elf_linking() {
  local f=$1 v n
  case "$(readelf -W -h "$f" | sed -n 's/^ *Type: *\([A-Z]*\).*/\1/p')" in
    EXEC | DYN) ;;
    *) return 0 ;;
  esac
  while read -r v; do
    glibc_ok "$v" || fail "$f" "needs GLIBC_$v, newer than $TIP_CC_CHECK_GLIBC"
  done < <(readelf -W --version-info "$f" | grep -oE 'GLIBC_[0-9]+(\.[0-9]+)+' | sed 's/^GLIBC_//' | sort -uV)
  while read -r n; do
    case "$allowed$shipped" in
      *" $n "*) ;;
      *) fail "$f" "needs $n, which is neither glibc's nor shipped" ;;
    esac
  done < <(readelf -W -d "$f" | sed -n 's/.*(NEEDED).*\[\(.*\)\]$/\1/p')
}

check_macho() {
  local f=$1 v found=0
  while read -r v; do
    found=1
    [ "$v" = "$TIP_CC_CHECK_MINOS" ] || fail "$f" "minos $v, not $TIP_CC_CHECK_MINOS"
  done < <("$otool" -l "$f" 2>/dev/null | awk '$1 == "minos" { print $2 }' | sort -u)
  [ "$found" = 1 ] || fail "$f" "has no LC_BUILD_VERSION"
}

otool=$(command -v otool || command -v llvm-otool || true)
found=0
while IFS= read -r -d '' f; do
  m=$(magic "$f")
  case "$m" in
    7f454c46*)
      found=1
      [ "$elf" = 0 ] || { check_elf_comments "$f"; check_elf_linking "$f"; }
      ;;
    cffaedfe* | cefaedfe* | cafebabe*)
      found=1
      check_macho "$f"
      ;;
    213c617263683e0a)
      found=1
      if [ -n "$otool" ] && "$otool" -l "$f" 2>/dev/null | grep -q LC_SEGMENT; then
        check_macho "$f"
      elif [ "$elf" = 1 ]; then
        check_elf_comments "$f"
      fi
      ;;
  esac
done < <(find "$stage" -type f -print0)

[ "$found" = 1 ] || fail "$stage" "no ELF, Mach-O or ar file to check"
exit "$failed"
