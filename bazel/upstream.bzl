"""Upstream source repositories and CI version overrides for dominic-r/tip.

Locally (`bazel build //targets/<name>:<platform>`), each upstream source comes from the default pinned commit in
targets/sources.json. In CI, workflows run resolve-version, check out the exact resolved commit into src/, and pass
--repo_env=TIP_TARGET=<name> --repo_env=TIP_SRC_DIR=/abs/path/to/src --repo_env=TIP_VERSION=<version>
--repo_env=TIP_UPSTREAM_SHA=<sha>.
"""

def _tip_env_impl(rctx):
    version = rctx.getenv("TIP_VERSION", "dev")
    sha = rctx.getenv("TIP_UPSTREAM_SHA", "")
    rctx.file("env.bzl", 'TIP_VERSION = %r\nTIP_UPSTREAM_SHA = %r\n' % (version, sha))
    rctx.file("BUILD.bazel", 'exports_files(["env.bzl"])\n')

_tip_env_repo = repository_rule(
    implementation = _tip_env_impl,
    environ = ["TIP_VERSION", "TIP_UPSTREAM_SHA"],
)

def _upstream_source_impl(rctx):
    override_target = rctx.getenv("TIP_TARGET", "")
    override_dir = rctx.getenv("TIP_SRC_DIR", "")
    override_sha = rctx.getenv("TIP_UPSTREAM_SHA", "")

    if override_dir and override_target == rctx.attr.target:
        # Pack the checked-out CI source tree (excluding .git) into a single tar so nested upstream BUILD.bazel files
        # never collide with Bazel packages and the action remains sandbox-friendly.
        res = rctx.execute(["tar", "--exclude=.git", "-C", override_dir, "-cf", "source.tar", "."])
        if res.return_code != 0:
            fail("pack TIP_SRC_DIR %s for %s: %s" % (override_dir, rctx.attr.target, res.stderr))
        sha = override_sha or rctx.attr.default_sha
        archive_file = "source.tar"
    else:
        url = "https://github.com/%s/archive/%s.tar.gz" % (rctx.attr.repo, rctx.attr.default_sha)
        rctx.download(url = url, output = "source.tar.gz")
        sha = rctx.attr.default_sha
        archive_file = "source.tar.gz"

    rctx.file("SHA", sha + "\n")
    rctx.file("BUILD.bazel", """package(default_visibility = ["//visibility:public"])

alias(
    name = "source",
    actual = %r,
)

exports_files([%r, "SHA"])
""" % (archive_file, archive_file))

_upstream_source_repo = repository_rule(
    implementation = _upstream_source_impl,
    attrs = {
        "target": attr.string(mandatory = True),
        "repo": attr.string(mandatory = True),
        "default_sha": attr.string(mandatory = True),
    },
    environ = ["TIP_TARGET", "TIP_SRC_DIR", "TIP_UPSTREAM_SHA"],
)

def _repo_name(target):
    return "upstream_" + target.replace("-", "_").replace(".", "_")

def _upstream_impl(mctx):
    _tip_env_repo(name = "tip_env")
    sources = json.decode(mctx.read(Label("//targets:sources.json")))
    for name, info in sorted(sources.items()):
        _upstream_source_repo(
            name = _repo_name(name),
            target = name,
            repo = info["repo"],
            default_sha = info["sha"],
        )
    return mctx.extension_metadata(reproducible = True)

upstream = module_extension(
    implementation = _upstream_impl,
    doc = "Provides @tip_env and @upstream_<target> source archives.",
)
