# BUILD.bazel of @upstream_quickjs, the quickjs-ng source tree (bazel/upstream.bzl).
package(default_visibility = ["//visibility:public"])

exports_files([
    "LICENSE",
    "quickjs.h",
    "quickjs-libc.h",
])

# What cmake() configures and builds from.
filegroup(
    name = "srcs",
    srcs = glob(["**"]),
)
