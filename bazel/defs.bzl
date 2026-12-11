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

export HOME="$WORK/home"
export GOPATH="$WORK/gopath"
export GOCACHE="$WORK/gocache"
export TMPDIR="$WORK/tmp"
mkdir -p "$HOME" "$GOPATH" "$GOCACHE" "$TMPDIR" "$WORK/src"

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
        "requires_network": attr.bool(default = False),
    },
)

def tip_package(
        name,
        platforms,
        script = "build.sh",
        smoke_test = None,
        package_dir = None,
        has_src = True,
        data = [],
        use_go = False,
        requires_network = False):
    """Declares per-platform reproducible .tar.gz targets (`:<os>_<arch>`) and an optional `:smoke` test."""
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
        sh_test(
            name = "smoke",
            srcs = [smoke_test],
            data = select({
                "//bazel:linux_amd64": [":linux_amd64"],
                "//bazel:linux_arm64": [":linux_arm64"],
                "//bazel:darwin_arm64": [":darwin_arm64"],
                "//bazel:darwin_amd64": [":darwin_amd64"],
            }),
            args = select({
                "//bazel:linux_amd64": ["$(rootpath :linux_amd64)"],
                "//bazel:linux_arm64": ["$(rootpath :linux_arm64)"],
                "//bazel:darwin_arm64": ["$(rootpath :darwin_arm64)"],
                "//bazel:darwin_amd64": ["$(rootpath :darwin_amd64)"],
            }),
        )
