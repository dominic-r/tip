"""empty_repo: a repository with an empty BUILD file, standing in for one that only registers toolchains tip never uses."""

def _empty_repo_impl(rctx):
    rctx.file("BUILD.bazel", "")

empty_repo = repository_rule(implementation = _empty_repo_impl)
