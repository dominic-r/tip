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

# The wasi-sdk release behind @wasi_sdk, which archives built with it name in their VERSIONS file.
WASI_SDK_TAG = "wasi-sdk-34"
_WASI_SDK_VER = "34.0"
_WASI_SDK_ASSETS = {
    "linux_amd64": (
        "https://github.com/WebAssembly/wasi-sdk/releases/download/%s/wasi-sdk-%s-x86_64-linux.tar.gz" % (WASI_SDK_TAG, _WASI_SDK_VER),
        "b761e3a0721dbae9c09a0059e5fdb2bf917d1b4a8a7b430fb3b5aafb0984b2c4",
        "wasi-sdk-%s-x86_64-linux" % _WASI_SDK_VER,
    ),
    "linux_arm64": (
        "https://github.com/WebAssembly/wasi-sdk/releases/download/%s/wasi-sdk-%s-arm64-linux.tar.gz" % (WASI_SDK_TAG, _WASI_SDK_VER),
        "f7e243dff54d60bcc576e94d6166b69f410f2500ae4a9ceef34315be10e77971",
        "wasi-sdk-%s-arm64-linux" % _WASI_SDK_VER,
    ),
    "darwin_arm64": (
        "https://github.com/WebAssembly/wasi-sdk/releases/download/%s/wasi-sdk-%s-arm64-macos.tar.gz" % (WASI_SDK_TAG, _WASI_SDK_VER),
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

# The leptonica release tesseract builds with, which its archive names in its VERSIONS file.
LEPTONICA_VER = "1.87.0"
_LEPTONICA_URL = "https://github.com/DanBloomberg/leptonica/archive/refs/tags/%s.tar.gz" % LEPTONICA_VER
_LEPTONICA_SHA256 = "fa2b40c5caea96d1bb93a97486262aed8731b69ce25a84a6bf5d25323e33f631"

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

# The BUILD.bazel of @wasi_sdk: a C/C++ toolchain for //platforms:wasi_wasm32 (WASI preview 1).
_WASI_SDK_BUILD = """load("@@//bazel:wasi_sdk.bzl", "wasi_sdk_cc_config")
load("@rules_cc//cc/toolchains:cc_toolchain.bzl", "cc_toolchain")

package(default_visibility = ["//visibility:public"])

exports_files(["TAG", "share/cmake/wasi-sdk-p1.cmake"])

# For tip_package's use_wasi.
filegroup(
    name = "tree",
    srcs = glob(["**"], exclude = ["BUILD.bazel", "REPO.bazel"]),
)

filegroup(
    name = "files",
    srcs = glob([
        "bin/clang*",
        "bin/llvm-*",
        "bin/lld",
        "bin/wasm-ld",
        "lib/clang/**",
        "lib/libLLVM*",
        "lib/libclang-cpp*",
        "share/wasi-sysroot/**",
    ]),
)

wasi_sdk_cc_config(
    name = "config",
    include_dirs = %r,
)

cc_toolchain(
    name = "cc",
    all_files = ":files",
    ar_files = ":files",
    compiler_files = ":files",
    dwp_files = ":files",
    linker_files = ":files",
    objcopy_files = ":files",
    strip_files = ":files",
    toolchain_config = ":config",
)

toolchain(
    name = "cc_toolchain",
    exec_compatible_with = %r,
    target_compatible_with = [
        "@platforms//os:wasi",
        "@platforms//cpu:wasm32",
        "@@//platforms:wasi_sdk",
    ],
    toolchain = ":cc",
    toolchain_type = "@bazel_tools//tools/cpp:toolchain_type",
)
"""

def _wasi_sdk_impl(rctx):
    plat = _host_platform(rctx)
    if plat not in _WASI_SDK_ASSETS:
        fail("wasi_sdk has no archive for host platform %s" % plat)
    url, sha256, strip_prefix = _WASI_SDK_ASSETS[plat]
    rctx.download_and_extract(url = url, sha256 = sha256, stripPrefix = strip_prefix)
    rctx.file("TAG", WASI_SDK_TAG + "\n")

    # clang reports headers by their real paths, which Bazel checks against these.
    clang_dirs = rctx.path("lib/clang").readdir()
    if len(clang_dirs) != 1:
        fail("wasi_sdk: expected one lib/clang/<version>, found %s" % clang_dirs)
    includes = [str(rctx.path("share/wasi-sysroot/include")), str(clang_dirs[0]) + "/include"]
    os_name, cpu = plat.split("_")
    exec_compatible_with = [
        "@platforms//os:" + {"darwin": "macos"}.get(os_name, os_name),
        "@platforms//cpu:" + {"amd64": "x86_64", "arm64": "aarch64"}[cpu],
    ]
    rctx.file("BUILD.bazel", _WASI_SDK_BUILD % (includes, exec_compatible_with))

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
    rctx.download_and_extract(url = _LEPTONICA_URL, sha256 = _LEPTONICA_SHA256, stripPrefix = "leptonica-" + LEPTONICA_VER)
    rctx.file("BUILD.bazel", """package(default_visibility = ["//visibility:public"])

# What cmake() configures and builds from.
filegroup(
    name = "srcs",
    srcs = glob(["**"], exclude = ["BUILD.bazel", "REPO.bazel"]),
)
""")

_leptonica_repo = repository_rule(implementation = _leptonica_impl)

def _toolchains_impl(mctx):
    _tip_go_repo(name = "tip_go")
    _wasi_sdk_repo(name = "wasi_sdk")
    _cmake_repo(name = "cmake")
    _ninja_repo(name = "ninja")
    _leptonica_repo(name = "leptonica_src")
    return mctx.extension_metadata(reproducible = True)

toolchains = module_extension(
    implementation = _toolchains_impl,
    doc = "Hash-pinned toolchains (tip_go, wasi_sdk, cmake, ninja) and static source archives (leptonica_src).",
)
