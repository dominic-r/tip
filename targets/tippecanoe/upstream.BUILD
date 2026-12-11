# BUILD.bazel of @upstream_tippecanoe, the tippecanoe source tree (bazel/upstream.bzl).
load("@rules_cc//cc:cc_binary.bzl", "cc_binary")
load("@rules_cc//cc:cc_library.bzl", "cc_library")

package(default_visibility = ["//visibility:public"])

exports_files([
    "LICENSE.md",
    "man/tippecanoe.1",
])

# The objects each program links, copied from the Makefile's link rules (`unit` is upstream's test, not installed).
# jsonpull/jsonpull.o and clipper2/src/clipper.engine.o come from the libraries below.
_PROGRAMS = {
    "tippecanoe": [
        "geojson",
        "tile",
        "pool",
        "mbtiles",
        "geometry",
        "projection",
        "memfile",
        "mvt",
        "serial",
        "main",
        "platform",
        "text",
        "dirtiles",
        "pmtiles_file",
        "plugin",
        "read_json",
        "write_json",
        "geobuf",
        "flatgeobuf",
        "evaluator",
        "geocsv",
        "csv",
        "geojson-loop",
        "json_logger",
        "visvalingam",
        "compression",
        "clip",
        "sort",
        "attribute",
        "thread",
        "shared_borders",
    ],
    "tippecanoe-enumerate": ["enumerate"],
    "tippecanoe-decode": [
        "decode",
        "projection",
        "mvt",
        "write_json",
        "text",
        "dirtiles",
        "pmtiles_file",
    ],
    "tile-join": [
        "tile-join",
        "platform",
        "projection",
        "mbtiles",
        "mvt",
        "memfile",
        "dirtiles",
        "text",
        "evaluator",
        "csv",
        "write_json",
        "pmtiles_file",
        "clip",
        "attribute",
        "thread",
        "read_json",
    ],
    "tippecanoe-json-tool": [
        "jsontool",
        "csv",
        "text",
        "geojson-loop",
    ],
    "tippecanoe-overzoom": [
        "overzoom",
        "mvt",
        "clip",
        "evaluator",
        "text",
        "attribute",
        "read_json",
        "projection",
    ],
}

# The Makefile's release flags (-O3 where Bazel's opt mode has -O2), its CXXFLAGS, and its INCLUDES (-I.
# -Iclipper2/include, in :headers); BUILD_INFO is empty unless make is given one.
_COPTS = ["-O3"]

_CXXOPTS = _COPTS + ["-std=c++17"]

_DEFINES = ["BUILD_INFO="]

cc_library(
    name = "headers",
    hdrs = glob(
        [
            "**/*.h",
            "**/*.hpp",
        ],
        exclude = ["tests/**"],
    ),
    includes = [
        ".",
        "clipper2/include",
    ],
)

# The one C file, compiled with CFLAGS (no -std=c++17).
cc_library(
    name = "jsonpull",
    srcs = ["jsonpull/jsonpull.c"],
    copts = _COPTS,
    local_defines = _DEFINES,
    deps = [":headers"],
)

cc_library(
    name = "clipper2",
    srcs = ["clipper2/src/clipper.engine.cpp"],
    copts = _CXXOPTS,
    local_defines = _DEFINES,
    deps = [":headers"],
)

# Only //platforms carry a C toolchain; tip_archive builds these for each of them.
[cc_binary(
    name = name,
    srcs = [o + ".cpp" for o in objects],
    copts = _CXXOPTS,
    linkopts = [
        "-lm",
        "-lpthread",
    ],
    local_defines = _DEFINES,
    target_compatible_with = ["@tip//platforms:zig"],
    deps = [
        ":clipper2",
        ":headers",
        ":jsonpull",
        "@sqlite3",
        "@zlib",
    ],
) for name, objects in _PROGRAMS.items()]
