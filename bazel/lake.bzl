"""tip_lake_build: `lake build` of a Lake project with upstream's Lean release, packed into release-sized parts."""

def _tip_lake_build_impl(ctx):
    out = ctx.actions.declare_directory(ctx.label.name)
    ctx.actions.run(
        executable = ctx.executable._tip,
        inputs = depset(
            [ctx.file.toolchain_file, ctx.file._lean_version, ctx.file._lake],
            transitive = [depset(ctx.files.srcs), depset(ctx.files._lean)],
        ),
        outputs = [out],
        arguments = [
            "lake-build",
            "--lake=" + ctx.file._lake.path,
            "--src=" + ctx.file.toolchain_file.dirname,
            "--lean-version=" + ctx.file._lean_version.path,
            "--target=" + ctx.attr.target,
            "--name=" + ctx.attr.dir,
            "--timeout=" + ctx.attr.build_timeout,
            "--out=" + out.path,
        ],
        # Lake clones the project's dependencies with git at the commits its lake-manifest.json pins (accepted
        # exception 3), and may download a dependency's prebuilt release archive with curl: both from the PATH of the
        # action environment, /bin:/usr/bin:/usr/local/bin under --incompatible_strict_action_env.
        use_default_shell_env = True,
        execution_requirements = {"requires-network": "1"},
        mnemonic = "LakeBuild",
        progress_message = "Building %{label} with lake",
    )
    return [DefaultInfo(files = depset([out]))]

_tip_lake_build = rule(
    implementation = _tip_lake_build_impl,
    attrs = {
        "srcs": attr.label(mandatory = True, doc = "Every file of the Lake project."),
        "toolchain_file": attr.label(
            mandatory = True,
            allow_single_file = True,
            doc = "The project's lean-toolchain, at its root; it must name the tag in targets/lean/version.",
        ),
        "target": attr.string(mandatory = True, doc = "The lake target to build, such as Mathlib."),
        "dir": attr.string(mandatory = True, doc = "The directory the project sits under in each part."),
        "build_timeout": attr.string(default = "0", doc = "Stop lake build after this long, such as 5h; 0 for no limit."),
        "_lake": attr.label(default = "//targets/lean:lake", allow_single_file = True, cfg = "exec"),
        "_lean": attr.label(default = "//targets/lean:files", cfg = "exec"),
        "_lean_version": attr.label(default = "//targets/lean:version", allow_single_file = True),
        "_tip": attr.label(default = "//tools/tip", executable = True, cfg = "exec"),
    },
)

def tip_lake_build(name, **kwargs):
    """`lake build` of `target`, with the Lean release in targets/lean for the execution platform.

    The output is directory `<name>` holding 01.tar.gz, 02.tar.gz and so on: the built project, files sorted by path,
    each part at most 4 GiB before compression and under GitHub's 2 GB asset limit after. Tagged manual: a Mathlib
    build takes hours.

    Args:
      name: the target's name.
      **kwargs: srcs, toolchain_file, target, dir, build_timeout.
    """
    _tip_lake_build(name = name, tags = ["manual"], **kwargs)
