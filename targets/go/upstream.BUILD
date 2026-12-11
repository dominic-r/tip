# BUILD.bazel of @upstream_go, the Go source tree (bazel/upstream.bzl).
package(default_visibility = ["//visibility:public"])

exports_files(["LICENSE"])

# What tip_go_toolchain copies and builds: the tree, without the files bazel/upstream.bzl adds.
filegroup(
    name = "srcs",
    srcs = glob(
        ["**"],
        exclude = [
            "BUILD.bazel",
            "REPO.bazel",
            "commit.bzl",
        ],
    ),
)
