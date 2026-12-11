# BUILD.bazel of @upstream_bazel_remote, the bazel-remote source tree (bazel/upstream.bzl).
package(default_visibility = ["//visibility:public"])

exports_files(["go.mod"])

# The Go module tip_go_binary builds from.
filegroup(
    name = "srcs",
    srcs = glob(["**"]),
)

filegroup(
    name = "licenses",
    srcs = glob(["LICENSE*"]),
)
