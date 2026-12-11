"""Go builds with the pinned @tip_go, for the target platform.

tip_go_binary builds a package of an upstream Go module; tip_go_toolchain builds Go itself.
"""

_GOOS = {"linux": "@platforms//os:linux", "darwin": "@platforms//os:macos"}
_GOARCH = {"amd64": "@platforms//cpu:x86_64", "arm64": "@platforms//cpu:aarch64"}

def _platform_value(ctx, values, kind):
    """Returns the key of `values` whose constraint attribute the target platform has."""
    for value in values:
        if ctx.target_platform_has_constraint(getattr(ctx.attr, "_%s_%s" % (kind, value))[platform_common.ConstraintValueInfo]):
            return value
    fail("%s: no %s for the target platform; tip builds Go for %s" % (ctx.label, kind, sorted(values)))

def _go_platform(ctx):
    """Returns the target platform's (GOOS, GOARCH), for a rule with _PLATFORM_ATTRS."""
    return _platform_value(ctx, _GOOS, "goos"), _platform_value(ctx, _GOARCH, "goarch")

_PLATFORM_ATTRS = {
    "_%s_%s" % (kind, value): attr.label(default = constraint)
    for kind, values in [("goos", _GOOS), ("goarch", _GOARCH)]
    for value, constraint in values.items()
}

# @tip_go, the Go that tip's own Go rules use (go_sdk.wrap in MODULE.bazel), run by `tip` on the execution platform.
_SDK_ATTRS = {
    "_go_sdk": attr.label(default = "@tip_go//:tree", cfg = "exec"),
    "_go_version": attr.label(default = "@tip_go//:VERSION", allow_single_file = True, cfg = "exec"),
    "_tip": attr.label(default = "//tools/tip", executable = True, cfg = "exec"),
}

def _tip_go_binary_impl(ctx):
    goos, goarch = _go_platform(ctx)
    out = ctx.actions.declare_file(ctx.attr.out)
    ldflags = ["-s", "-w"] + ["-X=%s=%s" % kv for kv in ctx.attr.x_defs.items()]
    ctx.actions.run(
        executable = ctx.executable._tip,
        inputs = depset([ctx.file.go_mod, ctx.file._go_version], transitive = [
            depset(ctx.files.srcs),
            depset(ctx.files._go_sdk),
        ]),
        outputs = [out],
        arguments = [
            "go-build",
            "--goroot=" + ctx.file._go_version.dirname,
            "--src=" + ctx.file.go_mod.dirname,
            "--goos=" + goos,
            "--goarch=" + goarch,
            "--ldflags=" + " ".join(ldflags),
            "--out=" + out.path,
            ctx.attr.package,
        ],
        # Module downloads go through the Go module proxy, verified by the module's go.sum.
        execution_requirements = {"requires-network": "1"},
        mnemonic = "GoBuild",
        progress_message = "Building %%{label} for %s/%s" % (goos, goarch),
    )
    return [DefaultInfo(files = depset([out]))]

_tip_go_binary = rule(
    implementation = _tip_go_binary_impl,
    attrs = {
        "srcs": attr.label(mandatory = True, doc = "Every file of the module."),
        "go_mod": attr.label(mandatory = True, allow_single_file = True, doc = "The module's go.mod."),
        "package": attr.string(mandatory = True, doc = "The package to build, relative to go_mod, such as ./cmd/x."),
        "out": attr.string(mandatory = True, doc = "The executable's name, which the target's name cannot be."),
        "x_defs": attr.string_dict(doc = "-X stamps, from import path.name to value."),
    } | _PLATFORM_ATTRS | _SDK_ATTRS,
)

def tip_go_binary(name, **kwargs):
    """`go build -trimpath -ldflags "-s -w -X ..."` of `package`, with cgo off, for the target platform.

    Built only through tip_archive, which sets the platform, so `bazel build //targets/...` does not build it for the
    host.

    Args:
      name: the target's name.
      **kwargs: srcs, go_mod, package, out, x_defs.
    """
    _tip_go_binary(name = name, tags = ["manual"], **kwargs)

def _tip_go_toolchain_impl(ctx):
    goos, goarch = _go_platform(ctx)
    out = ctx.actions.declare_directory(ctx.label.name + "/go")
    ctx.actions.run(
        executable = ctx.executable._tip,
        inputs = depset([ctx.file.root_file, ctx.file._go_version], transitive = [
            depset(ctx.files.srcs),
            depset(ctx.files._go_sdk),
        ]),
        outputs = [out],
        arguments = [
            "go-make",
            "--bootstrap=" + ctx.file._go_version.dirname,
            "--src=" + ctx.file.root_file.dirname,
            "--version=" + ctx.attr.version,
            "--goexperiment=" + ctx.attr.goexperiment,
            "--goos=" + goos,
            "--goarch=" + goarch,
            "--out=" + out.path,
        ],
        mnemonic = "GoMake",
        progress_message = "Building Go %s for %s/%s" % (ctx.attr.version, goos, goarch),
    )
    return [DefaultInfo(files = depset([out]))]

_tip_go_toolchain = rule(
    implementation = _tip_go_toolchain_impl,
    attrs = {
        "srcs": attr.label(mandatory = True, doc = "Every file of the Go source tree."),
        "root_file": attr.label(mandatory = True, allow_single_file = True, doc = "A file at the tree's root."),
        "version": attr.string(mandatory = True, doc = "The VERSION file's contents; go-dev for a local build."),
        "goexperiment": attr.string(doc = "The GOEXPERIMENT the toolchain enables by default."),
    } | _PLATFORM_ATTRS | _SDK_ATTRS,
)

def tip_go_toolchain(name, **kwargs):
    """The Go toolchain built from source for the target platform, as directory `<name>/go`, with cgo off by default.

    It bootstraps from @tip_go. Built only through tip_archive, which sets the platform.

    Args:
      name: the target's name.
      **kwargs: srcs, root_file, version, goexperiment.
    """
    _tip_go_toolchain(name = name, tags = ["manual"], **kwargs)
