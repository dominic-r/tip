"""Hash-pinned build toolchains and static build dependencies for dominic-r/tip."""

_TIP_GO_VERSION = "go1.28.99-d5.20261206.1"
_TIP_GO_TAG = "go1.28.99-d5.20261206.1-g6b5c4f5c4"
_TIP_GO_ASSETS = {
    "linux_amd64": (
        "https://github.com/dominic-r/tip/releases/download/%s/%s.linux-amd64.tar.gz" % (_TIP_GO_TAG, _TIP_GO_VERSION),
        "d771f32066249aeb43ee7486169dda13929b564b2eb8242b81362f7207c0e4c1",
    ),
    "linux_arm64": (
        "https://github.com/dominic-r/tip/releases/download/%s/%s.linux-arm64.tar.gz" % (_TIP_GO_TAG, _TIP_GO_VERSION),
        "6bb42f6b36946b676f898d1ee466719875252e2d20fd5c5a3769e57af378434f",
    ),
    "darwin_arm64": (
        "https://github.com/dominic-r/tip/releases/download/%s/%s.darwin-arm64.tar.gz" % (_TIP_GO_TAG, _TIP_GO_VERSION),
        "3671f325c4cca139214fef7c0cc323ba65a501c949bf59530f2f2c0ffe004155",
    ),
    "darwin_amd64": (
        "https://github.com/dominic-r/tip/releases/download/%s/%s.darwin-amd64.tar.gz" % (_TIP_GO_TAG, _TIP_GO_VERSION),
        "7a35a6190a004229cb462ccb36f3a08e5ada468d3634161d390509824401e2a7",
    ),
}

_WASI_SDK_TAG = "wasi-sdk-34"
_WASI_SDK_VER = "34.0"
_WASI_SDK_ASSETS = {
    "linux_amd64": (
        "https://github.com/WebAssembly/wasi-sdk/releases/download/%s/wasi-sdk-%s-x86_64-linux.tar.gz" % (_WASI_SDK_TAG, _WASI_SDK_VER),
        "b761e3a0721dbae9c09a0059e5fdb2bf917d1b4a8a7b430fb3b5aafb0984b2c4",
        "wasi-sdk-%s-x86_64-linux" % _WASI_SDK_VER,
    ),
    "linux_arm64": (
        "https://github.com/WebAssembly/wasi-sdk/releases/download/%s/wasi-sdk-%s-arm64-linux.tar.gz" % (_WASI_SDK_TAG, _WASI_SDK_VER),
        "f7e243dff54d60bcc576e94d6166b69f410f2500ae4a9ceef34315be10e77971",
        "wasi-sdk-%s-arm64-linux" % _WASI_SDK_VER,
    ),
    "darwin_arm64": (
        "https://github.com/WebAssembly/wasi-sdk/releases/download/%s/wasi-sdk-%s-arm64-macos.tar.gz" % (_WASI_SDK_TAG, _WASI_SDK_VER),
        "9c59398106b417f8f14913380fdf0097a8cc0ff4af9eb3ce0065a859e88d49e9",
        "wasi-sdk-%s-arm64-macos" % _WASI_SDK_VER,
    ),
}

_CMAKE_VER = "4.5.1"
_CMAKE_ASSETS = {
    "linux_amd64": (
        "https://github.com/Kitware/CMake/releases/download/v%s/cmake-%s-linux-x86_64.tar.gz" % (_CMAKE_VER, _CMAKE_VER),
        "83b71181fb62b4fe8f26067a9321448572e7a43bd04ff6c7f54a24c33698f16d",
        "cmake-%s-linux-x86_64" % _CMAKE_VER,
    ),
    "linux_arm64": (
        "https://github.com/Kitware/CMake/releases/download/v%s/cmake-%s-linux-aarch64.tar.gz" % (_CMAKE_VER, _CMAKE_VER),
        "3bec208f11ed96c173032eeaf97937c54dd246acefee22acd7794a6b4e70d536",
        "cmake-%s-linux-aarch64" % _CMAKE_VER,
    ),
    "darwin_arm64": (
        "https://github.com/Kitware/CMake/releases/download/v%s/cmake-%s-macos-universal.tar.gz" % (_CMAKE_VER, _CMAKE_VER),
        "e1fb288543e4eb2a410e385ecebc64323bda51f0205782f2b094ccd5d572ca2d",
        "cmake-%s-macos-universal/CMake.app/Contents" % _CMAKE_VER,
    ),
    "darwin_amd64": (
        "https://github.com/Kitware/CMake/releases/download/v%s/cmake-%s-macos-universal.tar.gz" % (_CMAKE_VER, _CMAKE_VER),
        "e1fb288543e4eb2a410e385ecebc64323bda51f0205782f2b094ccd5d572ca2d",
        "cmake-%s-macos-universal/CMake.app/Contents" % _CMAKE_VER,
    ),
}

_NINJA_VER = "1.13.2"
_NINJA_ASSETS = {
    "linux_amd64": (
        "https://github.com/ninja-build/ninja/releases/download/v%s/ninja-linux.zip" % _NINJA_VER,
        "5749cbc4e668273514150a80e387a957f933c6ed3f5f11e03fb30955e2bbead6",
    ),
    "linux_arm64": (
        "https://github.com/ninja-build/ninja/releases/download/v%s/ninja-linux-aarch64.zip" % _NINJA_VER,
        "fd2cacc8050a7f12a16a2e48f9e06fca5c14fc4c2bee2babb67b58be17a607fc",
    ),
    "darwin_arm64": (
        "https://github.com/ninja-build/ninja/releases/download/v%s/ninja-mac.zip" % _NINJA_VER,
        "c99048673aa765960a99cf10c6ddb9f1fad506099ff0a0e137ad8960a88f321b",
    ),
    "darwin_amd64": (
        "https://github.com/ninja-build/ninja/releases/download/v%s/ninja-mac.zip" % _NINJA_VER,
        "c99048673aa765960a99cf10c6ddb9f1fad506099ff0a0e137ad8960a88f321b",
    ),
}

_LEPTONICA_VER = "1.87.0"
_LEPTONICA_URL = "https://github.com/DanBloomberg/leptonica/archive/refs/tags/%s.tar.gz" % _LEPTONICA_VER
_LEPTONICA_SHA256 = "fa2b40c5caea96d1bb93a97486262aed8731b69ce25a84a6bf5d25323e33f631"

# C/C++ compilers for tip_package(pinned_cc = ...): zig cc on Linux, Apple Clang from a fixed Xcode on macOS.
# bazel/check_binaries.sh fails a build whose files carry another compiler, a newer glibc, or another macOS minimum.
_ZIG_VERSION = "0.17.1"
_ZIG_ASSETS = {
    "linux_amd64": (
        "https://ziglang.org/download/%s/zig-x86_64-linux-%s.tar.xz" % (_ZIG_VERSION, _ZIG_VERSION),
        "3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a",
        "zig-x86_64-linux-%s" % _ZIG_VERSION,
    ),
    "linux_arm64": (
        "https://ziglang.org/download/%s/zig-aarch64-linux-%s.tar.xz" % (_ZIG_VERSION, _ZIG_VERSION),
        "a1546d5646eb184437918d6635ca6b762a0e889eac09cef720ee7a1ed3fe7795",
        "zig-aarch64-linux-%s" % _ZIG_VERSION,
    ),
}

# The first line of `zig cc --version` for _ZIG_VERSION; every object zig emits carries it in .comment.
_ZIG_CLANG = "clang version 22.1.8"

# Oldest glibc the Linux files may need (Debian 13) and the macOS deployment target.
_GLIBC = "2.41"
_MACOS_MIN = "15.0"
_XCODE = "16.4"

def _host_platform(rctx):
    os_name = rctx.os.name
    arch = rctx.os.arch
    goos = "darwin" if os_name.startswith("mac") else os_name.split(" ")[0].lower()
    goarch = {"x86_64": "amd64", "amd64": "amd64", "aarch64": "arm64", "arm64": "arm64"}.get(arch, arch)
    return goos + "_" + goarch

def _tip_go_impl(rctx):
    plat = _host_platform(rctx)
    if plat not in _TIP_GO_ASSETS:
        fail("tip_go has no archive for host platform %s" % plat)
    url, sha256 = _TIP_GO_ASSETS[plat]
    rctx.download_and_extract(url = url, sha256 = sha256, stripPrefix = "go")
    rctx.file("BUILD.bazel", """package(default_visibility = ["//visibility:public"])

filegroup(
    name = "tree",
    srcs = glob(["**"], exclude = ["BUILD.bazel", "REPO.bazel"]),
)

exports_files(["bin/go", "VERSION"])
""")

_tip_go_repo = repository_rule(implementation = _tip_go_impl)

def _wasi_sdk_impl(rctx):
    plat = _host_platform(rctx)
    if plat not in _WASI_SDK_ASSETS:
        fail("wasi_sdk has no archive for host platform %s" % plat)
    url, sha256, strip_prefix = _WASI_SDK_ASSETS[plat]
    rctx.download_and_extract(url = url, sha256 = sha256, stripPrefix = strip_prefix)
    rctx.file("TAG", _WASI_SDK_TAG + "\n")
    rctx.file("BUILD.bazel", """package(default_visibility = ["//visibility:public"])

filegroup(
    name = "tree",
    srcs = glob(["**"], exclude = ["BUILD.bazel", "REPO.bazel"]),
)

exports_files(["TAG", "share/cmake/wasi-sdk-p1.cmake"])
""")

_wasi_sdk_repo = repository_rule(implementation = _wasi_sdk_impl)

def _cmake_impl(rctx):
    plat = _host_platform(rctx)
    if plat not in _CMAKE_ASSETS:
        fail("cmake has no archive for host platform %s" % plat)
    url, sha256, strip_prefix = _CMAKE_ASSETS[plat]
    rctx.download_and_extract(url = url, sha256 = sha256, stripPrefix = strip_prefix)
    rctx.file("BUILD.bazel", """package(default_visibility = ["//visibility:public"])

filegroup(
    name = "tree",
    srcs = glob(["**"], exclude = ["BUILD.bazel", "REPO.bazel"]),
)

exports_files(["bin/cmake"])
""")

_cmake_repo = repository_rule(implementation = _cmake_impl)

def _ninja_impl(rctx):
    plat = _host_platform(rctx)
    if plat not in _NINJA_ASSETS:
        fail("ninja has no archive for host platform %s" % plat)
    url, sha256 = _NINJA_ASSETS[plat]
    rctx.download_and_extract(url = url, sha256 = sha256)
    rctx.file("BUILD.bazel", """package(default_visibility = ["//visibility:public"])

exports_files(["ninja"])
""")

_ninja_repo = repository_rule(implementation = _ninja_impl)

def _leptonica_impl(rctx):
    rctx.download(url = _LEPTONICA_URL, sha256 = _LEPTONICA_SHA256, output = "leptonica.tar.gz")
    rctx.file("VERSION", _LEPTONICA_VER + "\n")
    rctx.file("BUILD.bazel", """package(default_visibility = ["//visibility:public"])

exports_files(["leptonica.tar.gz", "VERSION"])
""")

_leptonica_repo = repository_rule(implementation = _leptonica_impl)

_TIP_CC_CHECKS = """export TIP_CC_CHECK_COMMENT='{comment}'
export TIP_CC_CHECK_GLIBC='{glibc}'
export TIP_CC_CHECK_MINOS='{minos}'
"""

# Sourced by the _tip_stage wrapper with TIP_CC_ROOT (this repository) and TIP_PINNED_CC set. Targets at
# pinned_cc = "macos" keep the runner compiler on Linux.
_TIP_CC_ENV_LINUX = """if [ "${{TIP_PINNED_CC:-}}" = all ]; then
  export TIP_ZIG_TARGET='{target}'
  export ZIG_GLOBAL_CACHE_DIR="$TMPDIR/zig-cache" ZIG_LOCAL_CACHE_DIR="$TMPDIR/zig-cache"
  export PATH="$TIP_CC_ROOT/bin:$PATH"
  export CC=cc CXX=c++ AR=ar RANLIB=ranlib
  export CMAKE_TOOLCHAIN_FILE="$TIP_CC_ROOT/toolchain.cmake"
fi
"""

_TIP_CC_ENV_DARWIN = """if [ "${{TIP_PINNED_CC:-}}" = macos ] || [ "${{TIP_PINNED_CC:-}}" = all ]; then
  export DEVELOPER_DIR='/Applications/Xcode_{xcode}.app/Contents/Developer'
  if [ ! -d "$DEVELOPER_DIR" ]; then
    echo "Xcode {xcode} is not on this runner; set _XCODE in bazel/toolchains.bzl to an installed version" >&2
    exit 1
  fi
  export MACOSX_DEPLOYMENT_TARGET='{minos}'
fi
"""

# Each script finds zig next to itself, so the repository works from any execroot or sandbox path.
_TIP_CC_SCRIPT = """#!/bin/sh
exec "$(dirname "$0")/../zig/zig" {args} "$@"
"""

_TIP_CC_CMAKE = """set(CMAKE_C_COMPILER "${CMAKE_CURRENT_LIST_DIR}/bin/cc")
set(CMAKE_CXX_COMPILER "${CMAKE_CURRENT_LIST_DIR}/bin/c++")
set(CMAKE_AR "${CMAKE_CURRENT_LIST_DIR}/bin/ar")
set(CMAKE_RANLIB "${CMAKE_CURRENT_LIST_DIR}/bin/ranlib")
"""

def _tip_cc_impl(rctx):
    plat = _host_platform(rctx)
    env = _TIP_CC_CHECKS.format(comment = _ZIG_CLANG, glibc = _GLIBC, minos = _MACOS_MIN)
    if plat.startswith("darwin_"):
        env += _TIP_CC_ENV_DARWIN.format(xcode = _XCODE, minos = _MACOS_MIN)
    else:
        if plat not in _ZIG_ASSETS:
            fail("tip_cc has no zig archive for host platform %s" % plat)
        url, sha256, strip_prefix = _ZIG_ASSETS[plat]
        rctx.download_and_extract(url = url, sha256 = sha256, stripPrefix = strip_prefix, output = "zig")
        cpu = {"linux_amd64": "x86_64", "linux_arm64": "aarch64"}[plat]
        for name, args in [
            ("cc", 'cc -target "$TIP_ZIG_TARGET"'),
            ("c++", 'c++ -target "$TIP_ZIG_TARGET"'),
            ("ar", "ar"),
            ("ranlib", "ranlib"),
        ]:
            rctx.file("bin/" + name, _TIP_CC_SCRIPT.format(args = args), executable = True)
        rctx.file("toolchain.cmake", _TIP_CC_CMAKE)
        env += _TIP_CC_ENV_LINUX.format(target = "%s-linux-gnu.%s" % (cpu, _GLIBC))
    rctx.file("env.sh", env)
    rctx.file("BUILD.bazel", """package(default_visibility = ["//visibility:public"])

exports_files(["env.sh"])

filegroup(
    name = "files",
    srcs = glob(["**"], exclude = ["BUILD.bazel", "REPO.bazel", "env.sh"]),
)
""")

_tip_cc_repo = repository_rule(implementation = _tip_cc_impl)

def _toolchains_impl(mctx):
    _tip_go_repo(name = "tip_go")
    _wasi_sdk_repo(name = "wasi_sdk")
    _cmake_repo(name = "cmake")
    _ninja_repo(name = "ninja")
    _leptonica_repo(name = "leptonica_src")
    _tip_cc_repo(name = "tip_cc")
    return mctx.extension_metadata(reproducible = True)

toolchains = module_extension(
    implementation = _toolchains_impl,
    doc = "Hash-pinned toolchains (tip_go, wasi_sdk, cmake, ninja, tip_cc) and static source archives (leptonica_src).",
)
