"""tip_archive: release tarballs for each platform in //platforms, checked by `tip check`; tip_smoke tests them.

cc_public_headers names the headers C libraries publish, for a tarball's include/.
"""

load("@bazel_skylib//rules:native_binary.bzl", "native_test")
load("@bazel_skylib//rules:write_file.bzl", "write_file")
load("@rules_cc//cc/common:cc_info.bzl", "CcInfo")
load("@rules_pkg//pkg:providers.bzl", "PackageFilesInfo")
load("@rules_pkg//pkg:tar.bzl", "pkg_tar")
load("@tip_env//:env.bzl", "TIP_VERSION")

_PLATFORMS = ["linux_amd64", "linux_arm64", "darwin_amd64", "darwin_arm64"]
_WASM = "wasi_wasm32"
_CHECK_FLAGS = ["comment", "glibc", "minos"]

# Release files are optimized whatever the command line's --compilation_mode.
def _platform_transition_impl(_settings, attr):
    return {
        "//command_line_option:platforms": [str(attr.platform)],
        "//command_line_option:compilation_mode": "opt",
    }

_platform_transition = transition(
    implementation = _platform_transition_impl,
    inputs = [],
    outputs = ["//command_line_option:platforms", "//command_line_option:compilation_mode"],
)

def _tip_archive_impl(ctx):
    # Stage the files the tarball holds at their paths in it, so tip check sees the shipped names.
    stage = ctx.label.name + "_check"
    staged = []
    for src in ctx.attr.srcs:
        if PackageFilesInfo in src:
            files = src[PackageFilesInfo].dest_src_map.items()
        else:
            files = [(f.basename, f) for f in src[DefaultInfo].files.to_list()]
        for dest, f in files:
            # A directory output, such as a cmake() install's lib/, is staged as one link; tip check descends into it.
            declare = ctx.actions.declare_directory if f.is_directory else ctx.actions.declare_file
            link = declare(stage + "/" + dest)
            ctx.actions.symlink(output = link, target_file = f)
            staged.append(link)

    # A validation action needs an output: tip check writes the stamp only when every check passes.
    checked = ctx.actions.declare_file(stage + ".ok")
    ctx.actions.run(
        executable = ctx.executable._tip,
        inputs = staged,
        outputs = [checked],
        arguments = [
            "check",
            "--comment=" + ctx.attr.comment,
            "--glibc=" + ctx.attr.glibc,
            "--minos=" + ctx.attr.minos,
            "--stamp=" + checked.path,
        ] + ["%s/%s/%s" % (checked.dirname, stage, d) for d in ctx.attr.check_dirs],
        mnemonic = "TipCheck",
        progress_message = "Checking %{label}",
    )

    tarball = ctx.actions.declare_file(ctx.label.name + ".tar.gz")
    ctx.actions.symlink(output = tarball, target_file = ctx.files.tar[0])
    return [
        DefaultInfo(files = depset([tarball])),
        OutputGroupInfo(_validation = depset([checked])),
    ]

_tip_archive = rule(
    implementation = _tip_archive_impl,
    attrs = {
        "platform": attr.label(mandatory = True),
        "tar": attr.label(mandatory = True, allow_single_file = True, cfg = _platform_transition),
        "srcs": attr.label_list(mandatory = True, cfg = _platform_transition),
        "comment": attr.string(),
        "glibc": attr.string(),
        "minos": attr.string(),
        "check_dirs": attr.string_list(default = ["."]),
        "_tip": attr.label(default = "//tools/tip", executable = True, cfg = "exec"),
    },
)

def tip_version(name):
    """Returns the version being built: TIP_VERSION in CI, `<name>-dev` locally."""
    return TIP_VERSION if TIP_VERSION != "dev" else (name + "-dev")

def tip_archive(name, srcs, check, check_dirs = None, package_dir = None, platforms = {}, wasm = False):
    """Declares `:<os>_<arch>` for each platform in //platforms: `srcs` built for it, packed by pkg_tar, and checked.

    Building `:<os>_<arch>` writes `<os>_<arch>.tar.gz` in the package's bazel-bin directory.

    Args:
      name: names the pkg_tar targets behind the archives, and the `<name>-dev` version of local builds.
      srcs: what pkg_tar packs, such as pkg_files targets.
      check: the `tip check` flags, {"comment": ..., "glibc": ..., "minos": ...}; a missing or empty value skips that rule.
      check_dirs: the directories of the tarball `tip check` examines, such as ["go/bin"]; all of it by default.
      package_dir: the directory the files sit under in the tarball; `<version>.<os>-<arch>` by default.
      platforms: the platform to build an output with instead of //platforms:<os>_<arch>, such as
        {"darwin_arm64": "//platforms:darwin_arm64_xcode"}.
      wasm: declare only `:wasi_wasm32`, built for //platforms:wasi_wasm32, instead of the four native outputs.
    """
    unknown = [k for k in check if k not in _CHECK_FLAGS]
    if unknown:
        fail("tip_archive: unknown check keys %s; use %s" % (unknown, _CHECK_FLAGS))
    unknown = [k for k in platforms if k not in _PLATFORMS]
    if unknown:
        fail("tip_archive: unknown platforms %s; use %s" % (unknown, _PLATFORMS))
    if wasm and platforms:
        fail("tip_archive: wasm = True builds only //platforms:wasi_wasm32; drop platforms")
    version = tip_version(name)

    for plat in [_WASM] if wasm else _PLATFORMS:
        os_name, arch = plat.split("_")
        tar = "%s_%s_tar" % (name, plat)
        platform = platforms.get(plat, "//platforms:" + plat)
        pkg_tar(
            name = tar,
            srcs = srcs,
            extension = "tar.gz",
            package_dir = package_dir if package_dir != None else "%s.%s-%s" % (version, os_name, arch),
            # Built only through :<os>_<arch>, which sets the platform.
            tags = ["manual"],
        )
        _tip_archive(
            name = plat,
            platform = platform,
            tar = ":" + tar,
            srcs = srcs,
            # Xcode exists only on a macOS runner; elsewhere `bazel build //targets/...` skips the output.
            target_compatible_with = ["@platforms//os:macos"] if platform.endswith("_xcode") else [],
            check_dirs = check_dirs,
            visibility = ["//visibility:public"],
            **check
        )

def tip_smoke(name, checks, archive = None):
    """Declares a test that runs `tip smoke` on the host's archive from tip_archive in this package.

    Args:
      name: the test's name; `.github/actions/bazel-build` runs `:smoke`.
      checks: the `tip smoke` checks, a list such as [{"file": "lib/libx.a"}, {"run": ["bin/x", "--version"],
        "contains": "x "}], or a dict from //bazel config_setting labels to such lists when they differ by host.
      archive: the archive to test on every host instead of the host's, such as ":wasi_wasm32".
    """
    spec = name + "_checks"
    if type(checks) == "dict":
        content = select({k: [json.encode(v)] for k, v in checks.items()})
    else:
        content = [json.encode(checks)]
    write_file(
        name = spec,
        out = spec + ".json",
        content = content,
    )
    host = {"//conditions:default": archive} if archive else {"//bazel:" + p: ":" + p for p in _PLATFORMS}
    native_test(
        name = name,
        src = "//tools/tip",
        data = [":" + spec] + select({k: [v] for k, v in host.items()}),
        args = select({k: ["smoke", "$(rootpath %s)" % v, "$(rootpath :%s)" % spec] for k, v in host.items()}),
    )

def _cc_public_headers_impl(ctx):
    # A library with include_prefix or strip_include_prefix lists each header twice, as written and as its symlink
    # under _virtual_includes; both have one name in include/, so keep the header as written.
    return [DefaultInfo(files = depset([
        f
        for dep in ctx.attr.deps
        for f in dep[CcInfo].compilation_context.direct_public_headers
        if "/_virtual_includes/" not in f.path
    ]))]

cc_public_headers = rule(
    implementation = _cc_public_headers_impl,
    doc = """The `hdrs` of each library in `deps` (not their deps' headers), as files.

A BCR module's cc_library publishes its headers to dependents but need not export them as files a pkg_files can name.
""",
    attrs = {
        "deps": attr.label_list(mandatory = True, providers = [CcInfo]),
    },
)
