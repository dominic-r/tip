# BUILD.bazel of @upstream_mathlib, the mathlib4 source tree (bazel/upstream.bzl).
package(default_visibility = ["//visibility:public"])

exports_files(["lean-toolchain"])

# The Lake project tip_lake_build copies and builds, without the files Bazel adds to the tree, which would ship.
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
