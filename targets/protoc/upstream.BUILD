# BUILD.bazel of @upstream_protoc, the protobuf source tree (bazel/upstream.bzl).
package(default_visibility = ["//visibility:public"])

exports_files(["LICENSE"])

# What cmake() configures and builds from.
filegroup(
    name = "srcs",
    srcs = glob(["**"]),
)

# The well-known types and the other .proto files protoc's users import, without upstream's test protos (a base name
# with "test" in it, as before; test_protos/ holds four non-test files that stay).
filegroup(
    name = "protos",
    srcs = glob(
        ["src/google/protobuf/**/*.proto"],
        exclude = ["src/google/protobuf/**/*test*.proto"],
    ),
)
