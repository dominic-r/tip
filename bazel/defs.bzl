"""Reusable Starlark rule and macro for building and deterministically packaging dominic-r/tip targets."""

load("@rules_pkg//pkg:tar.bzl", "pkg_tar")
load("@rules_shell//shell:sh_test.bzl", "sh_test")
load("@tip_env//:env.bzl", "TIP_VERSION")

def _tip_stage_impl(ctx):
    stage = ctx.actions.declare_directory(ctx.label.name + "_stage")
    inputs = [ctx.file.script] + ctx.files.tools + ctx.files.data

    env = {
        "PLATFORM_OS": ctx.attr.os,
        "PLATFORM_ARCH": ctx.attr.arch,
        "VERSION": ctx.attr.version,
        "TARGET_NAME": ctx.attr.target_name,
        "STAGE_DIR": stage.path,
    }
    if ctx.file.src_archive:
        env["SRC_ARCHIVE"] = ctx.file.src_archive.path
        inputs.append(ctx.file.src_archive)
    if ctx.file.sha_file:
        env["SHA_FILE"] = ctx.file.sha_file.path
        inputs.append(ctx.file.sha_file)
    if ctx.file.go_bin:
        env["BAZEL_GO_BIN"] = ctx.file.go_bin.path
        inputs.append(ctx.file.go_bin)
    if ctx.file.wasi_cmake:
        env["BAZEL_WASI_CMAKE"] = ctx.file.wasi_cmake.path
        inputs.append(ctx.file.wasi_cmake)
    if ctx.file.wasi_tag:
        env["BAZEL_WASI_TAG"] = ctx.file.wasi_tag.path
        inputs.append(ctx.file.wasi_tag)
    if ctx.file.cmake_bin:
        env["BAZEL_CMAKE_BIN"] = ctx.file.cmake_bin.path
        inputs.append(ctx.file.cmake_bin)
    if ctx.file.ninja_bin:
        env["BAZEL_NINJA_BIN"] = ctx.file.ninja_bin.path
        inputs.append(ctx.file.ninja_bin)
    if ctx.file.leptonica_archive:
        env["BAZEL_LEPTONICA_ARCHIVE"] = ctx.file.leptonica_archive.path
        inputs.append(ctx.file.leptonica_archive)
    if ctx.file.leptonica_version:
        env["BAZEL_LEPTONICA_VERSION"] = ctx.file.leptonica_version.path
        inputs.append(ctx.file.leptonica_version)
    if ctx.attr.pinned_cc:
        env["TIP_PINNED_CC"] = ctx.attr.pinned_cc
        env["CC_ENV"] = ctx.file.cc_env.path
        env["CC_CHECK"] = ctx.file.cc_check.path
        inputs += [ctx.file.cc_env, ctx.file.cc_check] + ctx.files.cc_files

    exec_reqs = {}
    if ctx.attr.requires_network:
        exec_reqs["requires-network"] = "1"

    wrapper = """set -euo pipefail
ROOT="$PWD"
export WORKSPACE_ROOT="$ROOT"
export STAGE_DIR="$ROOT/$STAGE_DIR"
mkdir -p "$STAGE_DIR"
WORK="$(mktemp -d)"
trap 'chmod -R u+w "$WORK" 2>/dev/null || true; rm -rf "$WORK"' EXIT

if [ -n "${SHA_FILE:-}" ]; then
  export UPSTREAM_SHA="$(cat "$ROOT/$SHA_FILE")"
else
  export UPSTREAM_SHA=""
fi

if [ -n "${TIP_GO_ROOT:-}" ] && [ -x "${TIP_GO_ROOT}/bin/go" ]; then
  export GOROOT="$TIP_GO_ROOT"
  export PATH="$GOROOT/bin:$PATH"
  export GOTOOLCHAIN=local
elif [ -n "${BAZEL_GO_BIN:-}" ]; then
  export GOROOT="$(cd "$(dirname "$ROOT/$BAZEL_GO_BIN")/.." && pwd)"
  export PATH="$GOROOT/bin:$PATH"
  export GOTOOLCHAIN=local
fi

if [ -n "${BAZEL_CMAKE_BIN:-}" ]; then
  export PATH="$(cd "$(dirname "$ROOT/$BAZEL_CMAKE_BIN")" && pwd):$PATH"
fi
if [ -n "${BAZEL_NINJA_BIN:-}" ]; then
  export PATH="$(cd "$(dirname "$ROOT/$BAZEL_NINJA_BIN")" && pwd):$PATH"
fi
if [ -n "${BAZEL_WASI_CMAKE:-}" ]; then
  export WASI_SDK_PATH="$(cd "$(dirname "$ROOT/$BAZEL_WASI_CMAKE")/../.." && pwd)"
  export WASI_SDK_TAG="$(cat "$ROOT/$BAZEL_WASI_TAG")"
fi
if [ -n "${BAZEL_LEPTONICA_ARCHIVE:-}" ]; then
  export LEPTONICA_ARCHIVE="$ROOT/$BAZEL_LEPTONICA_ARCHIVE"
  export LEPTONICA_VERSION="$(cat "$ROOT/$BAZEL_LEPTONICA_VERSION")"
fi

export HOME="$WORK/home"
export GOPATH="$WORK/gopath"
export GOCACHE="$WORK/gocache"
export TMPDIR="$WORK/tmp"
mkdir -p "$HOME" "$GOPATH" "$GOCACHE" "$TMPDIR" "$WORK/src"

if [ -n "${CC_ENV:-}" ]; then
  export TIP_CC_ROOT="$ROOT/$(dirname "$CC_ENV")"
  . "$ROOT/$CC_ENV"
fi

if [ -n "${SRC_ARCHIVE:-}" ]; then
  export SRC_ARCHIVE="$ROOT/$SRC_ARCHIVE"
  case "$SRC_ARCHIVE" in
    *.tar.gz) tar -xzf "$SRC_ARCHIVE" --strip-components=1 -C "$WORK/src" ;;
    *.tar)    tar -xf  "$SRC_ARCHIVE" -C "$WORK/src" ;;
    *)        echo "unsupported SRC_ARCHIVE: $SRC_ARCHIVE" >&2; exit 1 ;;
  esac
fi

cd "$WORK/src"
bash "$ROOT/$1"
if [ -n "${CC_CHECK:-}" ]; then
  bash "$ROOT/$CC_CHECK" "$STAGE_DIR"
fi
"""

    ctx.actions.run_shell(
        inputs = depset(inputs),
        outputs = [stage],
        command = wrapper,
        arguments = [ctx.file.script.path],
        env = env,
        use_default_shell_env = True,
        execution_requirements = exec_reqs,
        mnemonic = "TipBuild",
        progress_message = "Building %s (%s/%s)" % (ctx.attr.target_name, ctx.attr.os, ctx.attr.arch),
    )
    return [DefaultInfo(files = depset([stage]))]

_tip_stage = rule(
    implementation = _tip_stage_impl,
    attrs = {
        "target_name": attr.string(mandatory = True),
        "os": attr.string(mandatory = True),
        "arch": attr.string(mandatory = True),
        "version": attr.string(mandatory = True),
        "src_archive": attr.label(allow_single_file = True),
        "sha_file": attr.label(allow_single_file = True),
        "script": attr.label(allow_single_file = True, mandatory = True),
        "tools": attr.label_list(allow_files = True),
        "data": attr.label_list(allow_files = True),
        "go_bin": attr.label(allow_single_file = True),
        "wasi_cmake": attr.label(allow_single_file = True),
        "wasi_tag": attr.label(allow_single_file = True),
        "cmake_bin": attr.label(allow_single_file = True),
        "ninja_bin": attr.label(allow_single_file = True),
        "leptonica_archive": attr.label(allow_single_file = True),
        "leptonica_version": attr.label(allow_single_file = True),
        "pinned_cc": attr.string(values = ["", "macos", "all"]),
        "cc_env": attr.label(allow_single_file = True),
        "cc_check": attr.label(allow_single_file = True),
        "cc_files": attr.label_list(allow_files = True),
        "requires_network": attr.bool(default = False),
    },
)

def tip_package(
        name,
        platforms,
        script = "build.sh",
        smoke_test = None,
        smoke_target = None,
        package_dir = None,
        has_src = True,
        data = [],
        use_go = False,
        use_wasi = False,
        use_cmake = False,
        use_ninja = False,
        use_leptonica = False,
        pinned_cc = "",
        requires_network = False):
    """Declares per-platform reproducible .tar.gz targets (`:<os>_<arch>`) and an optional `:smoke` test.

    pinned_cc: "" keeps the runner compiler; "macos" pins Xcode and the deployment target on macOS; "all" also builds
    with zig cc on Linux. Either value runs bazel/check_binaries.sh on the staged files.
    """
    version = TIP_VERSION if TIP_VERSION != "dev" else (name + "-dev")

    tools = []
    extra = {}
    if has_src:
        repo = "@upstream_" + name.replace("-", "_").replace(".", "_")
        extra["src_archive"] = repo + "//:source"
        extra["sha_file"] = repo + "//:SHA"
    if use_go:
        tools.append("@tip_go//:tree")
        extra["go_bin"] = "@tip_go//:bin/go"
    if use_wasi:
        tools.append("@wasi_sdk//:tree")
        extra["wasi_cmake"] = "@wasi_sdk//:share/cmake/wasi-sdk-p1.cmake"
        extra["wasi_tag"] = "@wasi_sdk//:TAG"
    if use_cmake:
        tools.append("@cmake//:tree")
        extra["cmake_bin"] = "@cmake//:bin/cmake"
    if use_ninja:
        extra["ninja_bin"] = "@ninja//:ninja"
    if use_leptonica:
        extra["leptonica_archive"] = "@leptonica_src//:leptonica.tar.gz"
        extra["leptonica_version"] = "@leptonica_src//:VERSION"
    if pinned_cc:
        extra["pinned_cc"] = pinned_cc
        extra["cc_env"] = "@tip_cc//:env.sh"
        extra["cc_check"] = "//bazel:check_binaries.sh"
        if pinned_cc == "all":
            extra["cc_files"] = ["@tip_cc//:files"]

    for plat in platforms:
        os_name, arch = plat.split("/")
        label = "%s_%s" % (os_name, arch)
        stage_name = label + "_stage"
        _tip_stage(
            name = stage_name,
            target_name = name,
            os = os_name,
            arch = arch,
            version = version,
            script = script,
            tools = tools,
            data = data,
            requires_network = requires_network,
            **extra
        )
        pkg_tar(
            name = label,
            srcs = [":" + stage_name],
            extension = "tar.gz",
            package_dir = package_dir if package_dir != None else ("%s.%s-%s" % (version, os_name, arch)),
            strip_prefix = stage_name + "_stage",
            visibility = ["//visibility:public"],
        )

    if smoke_test:
        if smoke_target:
            smoke_data = [":" + smoke_target]
            smoke_args = ["$(rootpath :%s)" % smoke_target]
        else:
            smoke_data = select({
                "//bazel:linux_amd64": [":linux_amd64"],
                "//bazel:linux_arm64": [":linux_arm64"],
                "//bazel:darwin_arm64": [":darwin_arm64"],
                "//bazel:darwin_amd64": [":darwin_amd64"],
            })
            smoke_args = select({
                "//bazel:linux_amd64": ["$(rootpath :linux_amd64)"],
                "//bazel:linux_arm64": ["$(rootpath :linux_arm64)"],
                "//bazel:darwin_arm64": ["$(rootpath :darwin_arm64)"],
                "//bazel:darwin_amd64": ["$(rootpath :darwin_amd64)"],
            })
        sh_test(
            name = "smoke",
            srcs = [smoke_test],
            data = smoke_data,
            args = smoke_args,
        )
