# BUILD.bazel of @upstream_tesseract, the tesseract source tree (bazel/upstream.bzl) with wasi.patch applied.
package(default_visibility = ["//visibility:public"])

exports_files([
    "LICENSE",
    "include/tesseract/capi.h",
])

# What cmake() configures and builds from.
filegroup(
    name = "srcs",
    srcs = glob(["**"]),
)
