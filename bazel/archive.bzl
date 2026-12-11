"""tip_archive: release tarballs built for each platform in //platforms and checked by `tip check`."""

load("@rules_pkg//pkg:providers.bzl", "PackageFilesInfo")
load("@rules_pkg//pkg:tar.bzl", "pkg_tar")
load("@tip_env//:env.bzl", "TIP_VERSION")

_PLATFORMS = ["linux_amd64", "linux_arm64", "darwin_amd64", "darwin_arm64"]
_CHECK_FLAGS = ["comment", "glibc", "minos"]

def _platform_transition_impl(_settings, attr):
    return {"//command_line_option:platforms": [str(attr.platform)]}

_platform_transition = transition(
    implementation = _platform_transition_impl,
    inputs = [],
    outputs = ["//command_line_option:platforms"],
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
            link = ctx.actions.declare_file(stage + "/" + dest)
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
            checked.dirname + "/" + stage,
        ],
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
        "_tip": attr.label(default = "//tools/tip", executable = True, cfg = "exec"),
    },
)

def tip_archive(name, srcs, check, package_dir = None):
    """Declares `:<os>_<arch>` for each platform in //platforms: `srcs` built for it, packed by pkg_tar, and checked.

    Building `:<os>_<arch>` writes `<os>_<arch>.tar.gz` in the package's bazel-bin directory.

    Args:
      name: names the pkg_tar targets behind the archives, and the `<name>-dev` version of local builds.
      srcs: what pkg_tar packs, such as pkg_files targets.
      check: the `tip check` flags, {"comment": ..., "glibc": ..., "minos": ...}; a missing or empty value skips that rule.
      package_dir: the directory the files sit under in the tarball; `<version>.<os>-<arch>` by default.
    """
    unknown = [k for k in check if k not in _CHECK_FLAGS]
    if unknown:
        fail("tip_archive: unknown check keys %s; use %s" % (unknown, _CHECK_FLAGS))
    version = TIP_VERSION if TIP_VERSION != "dev" else (name + "-dev")

    for plat in _PLATFORMS:
        os_name, arch = plat.split("_")
        tar = "%s_%s_tar" % (name, plat)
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
            platform = "//platforms:" + plat,
            tar = ":" + tar,
            srcs = srcs,
            visibility = ["//visibility:public"],
            **check
        )
