"""Upstream source repositories and CI version overrides for dominic-r/tip.

Locally (`bazel build //targets/<name>:<platform>`), each upstream source comes from the default pinned commit in
targets/sources.json. In CI, workflows run resolve-version, check out the exact resolved commit into src/, and pass
--repo_env=TIP_TARGET=<name> --repo_env=TIP_SRC_DIR=/abs/path/to/src --repo_env=TIP_VERSION=<version>
--repo_env=TIP_UPSTREAM_SHA=<sha>.

A sources.json entry with "tree": true is a source tree instead of a tarball: @upstream_<name> holds the commit's files
with targets/<name>/upstream.BUILD as its BUILD.bazel, for Starlark rules to build, and commit.bzl, whose COMMIT names
the commit. It ignores TIP_SRC_DIR and downloads TIP_UPSTREAM_SHA from GitHub. The entry's "patches" names patch files
in targets/<name>/, applied in order with -p1 by Bazel's own patcher, which takes `git diff` output (it rejected a plain
`diff -ru` of the same change). Its "delete" names paths removed before anything else, such as a symlink loop that
Bazel's glob cannot read.

The "sqlite" entry names the amalgamation zip by "url" and "sha256" instead; CI passes the release `tip resolve sqlite`
found as --repo_env=TIP_SQLITE_URL=<url> --repo_env=TIP_SQLITE_SHA256=<sha256>.

@upstream_lean_<platform> is leanprover/lean4's release asset for the tag in targets/lean/version, verified by the
SHA-256 targets/lean/sha256.json pins for it. CI passes the SHA-256s `tip resolve lean` read from the release as
--repo_env=TIP_LEAN_SHA256S=<JSON object, asset name to SHA-256>.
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

# Files that would make Bazel read upstream's own build definitions instead of upstream.BUILD.
_UPSTREAM_BUILD_FILES = ["BUILD", "BUILD.bazel", "WORKSPACE", "WORKSPACE.bazel", "MODULE.bazel", "REPO.bazel"]

def _upstream_tree_impl(rctx):
    sha = rctx.attr.default_sha
    if rctx.getenv("TIP_TARGET", "") == rctx.attr.target:
        sha = rctx.getenv("TIP_UPSTREAM_SHA", "")
        if not sha:
            fail("TIP_TARGET is %s but TIP_UPSTREAM_SHA is empty; set it to the commit to build" % rctx.attr.target)
    rctx.download_and_extract(
        url = "https://github.com/%s/archive/%s.tar.gz" % (rctx.attr.repo, sha),
        stripPrefix = "%s-%s" % (rctx.attr.repo.split("/")[1], sha),
    )
    for path in rctx.attr.delete:
        if not rctx.delete(path):
            fail("%s at %s has no %s; drop it from targets/sources.json" % (rctx.attr.repo, sha, path))

    # Starlark has no while loop; the bound is far above any upstream's directory count.
    dirs = [rctx.path(".")]
    for _ in range(1000000):
        if not dirs:
            break
        for p in dirs.pop().readdir():
            if p.is_dir:
                dirs.append(p)
            elif p.basename in _UPSTREAM_BUILD_FILES:
                rctx.delete(p)
    for patch in rctx.attr.patches:
        rctx.patch(patch, strip = 1)
    rctx.file("commit.bzl", "COMMIT = %r\n" % sha)
    rctx.symlink(rctx.attr.build_file, "BUILD.bazel")

_upstream_tree_repo = repository_rule(
    implementation = _upstream_tree_impl,
    attrs = {
        "target": attr.string(mandatory = True),
        "repo": attr.string(mandatory = True),
        "default_sha": attr.string(mandatory = True),
        "build_file": attr.label(mandatory = True, allow_single_file = True),
        "patches": attr.label_list(allow_files = [".patch"]),
        "delete": attr.string_list(),
    },
    environ = ["TIP_TARGET", "TIP_UPSTREAM_SHA"],
)

def _sqlite_amalgamation_impl(rctx):
    url, sha256 = rctx.getenv("TIP_SQLITE_URL", ""), rctx.getenv("TIP_SQLITE_SHA256", "")
    if bool(url) != bool(sha256):
        fail("set TIP_SQLITE_URL and TIP_SQLITE_SHA256 together, or neither to build the pin in targets/sources.json")
    if not url:
        url, sha256 = rctx.attr.url, rctx.attr.sha256
    zip_name = url.rsplit("/", 1)[1]
    if not zip_name.startswith("sqlite-amalgamation-") or not zip_name.endswith(".zip"):
        fail("%s does not name a sqlite-amalgamation-*.zip" % url)
    rctx.download_and_extract(url = url, sha256 = sha256, stripPrefix = zip_name.removesuffix(".zip"))

    version = ""
    for line in rctx.read("sqlite3.h").splitlines():
        if line.startswith("#define SQLITE_VERSION "):
            version = line.split('"')[1]
            break
    if not version or version.strip("0123456789.") or version.count(".") != 2:
        fail("sqlite3.h in %s has no #define SQLITE_VERSION \"x.y.z\"" % url)
    rctx.file("VERSION", version + "\n")
    rctx.symlink(rctx.attr.build_file, "BUILD.bazel")

_sqlite_amalgamation_repo = repository_rule(
    implementation = _sqlite_amalgamation_impl,
    attrs = {
        "url": attr.string(mandatory = True),
        "sha256": attr.string(mandatory = True),
        "build_file": attr.label(mandatory = True, allow_single_file = True),
    },
    environ = ["TIP_SQLITE_URL", "TIP_SQLITE_SHA256"],
)

# Lean's release asset for each tip platform: lean-<version>-<suffix>.tar.zst.
_LEAN_ASSETS = {
    "linux_amd64": "linux",
    "linux_arm64": "linux_aarch64",
    "darwin_amd64": "darwin",
    "darwin_arm64": "darwin_aarch64",
}

def _lean_release_impl(rctx):
    sha256 = rctx.attr.sha256
    resolved = rctx.getenv("TIP_LEAN_SHA256S", "")
    if resolved:
        sha256 = json.decode(resolved).get(rctx.attr.asset, "")
        if not sha256:
            fail("TIP_LEAN_SHA256S has no %s" % rctx.attr.asset)
    if not sha256:
        fail("targets/lean/sha256.json has no %s; add the SHA-256s `bazel run //tools/tip -- resolve lean` prints" %
             rctx.attr.asset)
    rctx.download_and_extract(
        url = "https://github.com/leanprover/lean4/releases/download/%s/%s" % (rctx.attr.tag, rctx.attr.asset),
        sha256 = sha256,
        stripPrefix = rctx.attr.asset.removesuffix(".tar.zst"),
    )
    rctx.file("BUILD.bazel", """package(default_visibility = ["//visibility:public"])

filegroup(
    name = "files",
    srcs = [
        ":bin",
        ":data",
    ],
)

# Upstream's executables, the only files it ships with an executable bit.
filegroup(
    name = "bin",
    srcs = glob(["bin/**"]),
)

filegroup(
    name = "data",
    srcs = glob(["**"], exclude = ["bin/**", "BUILD.bazel", "REPO.bazel"]),
)

exports_files(["bin/lake"])
""")

_lean_release_repo = repository_rule(
    implementation = _lean_release_impl,
    attrs = {
        "tag": attr.string(mandatory = True),
        "asset": attr.string(mandatory = True),
        "sha256": attr.string(doc = "The SHA-256 from targets/lean/sha256.json; empty when the file lacks the asset."),
    },
    environ = ["TIP_LEAN_SHA256S"],
)

def _lean_repos(mctx):
    tag = mctx.read(Label("//targets/lean:version")).strip()
    pins = json.decode(mctx.read(Label("//targets/lean:sha256.json")))
    for plat, suffix in _LEAN_ASSETS.items():
        asset = "lean-%s-%s.tar.zst" % (tag.removeprefix("v"), suffix)
        _lean_release_repo(name = "upstream_lean_" + plat, tag = tag, asset = asset, sha256 = pins.get(asset, ""))

def _repo_name(target):
    return "upstream_" + target.replace("-", "_").replace(".", "_")

def _upstream_impl(mctx):
    _tip_env_repo(name = "tip_env")
    sources = json.decode(mctx.read(Label("//targets:sources.json")))
    for name, info in sorted(sources.items()):
        if "url" in info:
            _sqlite_amalgamation_repo(
                name = _repo_name(name),
                url = info["url"],
                sha256 = info["sha256"],
                build_file = Label("//targets/%s:upstream.BUILD" % name),
            )
        elif info.get("tree"):
            _upstream_tree_repo(
                name = _repo_name(name),
                target = name,
                repo = info["repo"],
                default_sha = info["sha"],
                build_file = Label("//targets/%s:upstream.BUILD" % name),
                patches = [Label("//targets/%s:%s" % (name, f)) for f in info.get("patches", [])],
                delete = info.get("delete", []),
            )
        else:
            _upstream_source_repo(
                name = _repo_name(name),
                target = name,
                repo = info["repo"],
                default_sha = info["sha"],
            )
    _lean_repos(mctx)
    return mctx.extension_metadata(reproducible = True)

upstream = module_extension(
    implementation = _upstream_impl,
    doc = "Provides @tip_env, @upstream_<target> source archives and trees, @upstream_sqlite and @upstream_lean_<platform>.",
)
