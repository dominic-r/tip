"""Hash-pinned build toolchains and static build dependencies for dominic-r/tip."""

_TIP_GO_VERSION = "go1.28.99-d5.20261211.2"
_TIP_GO_TAG = "go1.28.99-d5.20261211.2-g24e8bc0b4"
_TIP_GO_ASSETS = {
    "linux_amd64": (
        "https://github.com/dominic-r/tip/releases/download/%s/%s.linux-amd64.tar.gz" % (_TIP_GO_TAG, _TIP_GO_VERSION),
        "8063b198948669427dc5895800da50db8a9e5f7efb357fcf102937c6c471ac16",
    ),
    "linux_arm64": (
        "https://github.com/dominic-r/tip/releases/download/%s/%s.linux-arm64.tar.gz" % (_TIP_GO_TAG, _TIP_GO_VERSION),
        "218fc4d39d77a2bca5656af162c3f0bad58942c44a92d90ae11f59912b2468c9",
    ),
    "darwin_arm64": (
        "https://github.com/dominic-r/tip/releases/download/%s/%s.darwin-arm64.tar.gz" % (_TIP_GO_TAG, _TIP_GO_VERSION),
        "9e6457c7821db0ac3fda2131b72a3bc4fae86312ffcaedd013685de9a85808cb",
    ),
    "darwin_amd64": (
        "https://github.com/dominic-r/tip/releases/download/%s/%s.darwin-amd64.tar.gz" % (_TIP_GO_TAG, _TIP_GO_VERSION),
        "1622dc7669e63dc12eac2914cdb812f339a3e398851cdc1abbb7b310053ac41c",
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

exports_files(["VERSION"])
""")

_tip_go_repo = repository_rule(implementation = _tip_go_impl)

# The BUILD.bazel of @wasi_sdk: a C/C++ toolchain for //platforms:wasi_wasm32 (WASI preview 1).
_WASI_SDK_BUILD = """load("@@//bazel:wasi_sdk.bzl", "wasi_sdk_cc_config")
load("@rules_cc//cc/toolchains:cc_toolchain.bzl", "cc_toolchain")

package(default_visibility = ["//visibility:public"])

exports_files(["TAG"])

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
    _leptonica_repo(name = "leptonica_src")
    return mctx.extension_metadata(reproducible = True)

toolchains = module_extension(
    implementation = _toolchains_impl,
    doc = "Hash-pinned toolchains (tip_go, wasi_sdk) and static source trees (leptonica_src).",
)
