# BUILD.bazel of @upstream_sqlite, the sqlite amalgamation (bazel/upstream.bzl).
load("@rules_cc//cc:cc_library.bzl", "cc_library")

package(default_visibility = ["//visibility:public"])

exports_files([
    "VERSION",
    "shell.c",
    "sqlite3.h",
    "sqlite3ext.h",
])

# The features of sqlite-3.55.0-d5.20261211.1's libsqlite3.a, built by `configure --all --disable-load-extension`.
_FEATURES = [
    "SQLITE_THREADSAFE=1",
    "SQLITE_ENABLE_MATH_FUNCTIONS",
    "SQLITE_ENABLE_PERCENTILE",
    "SQLITE_OMIT_LOAD_EXTENSION",
    "SQLITE_ENABLE_FTS3",
    "SQLITE_ENABLE_FTS4",
    "SQLITE_ENABLE_FTS5",
    "SQLITE_ENABLE_RTREE",
    "SQLITE_ENABLE_GEOPOLY",
    "SQLITE_ENABLE_SESSION",
    "SQLITE_ENABLE_PREUPDATE_HOOK",
    "SQLITE_ENABLE_DBPAGE_VTAB",
    "SQLITE_ENABLE_DBSTAT_VTAB",
    "SQLITE_ENABLE_CARRAY",
]

# configure builds the sqlite3 shell from its own copy of sqlite3.c with these too (OPT_SHELL in
# autosetup/sqlite-config.tcl), so the shell rejects double-quoted strings and offers the extra virtual tables.
_SHELL_FEATURES = [
    "SQLITE_DQS=0",
    "SQLITE_ENABLE_EXPLAIN_COMMENTS",
    "SQLITE_ENABLE_UNKNOWN_SQL_FUNCTION",
    "SQLITE_ENABLE_STMTVTAB",
    "SQLITE_ENABLE_BYTECODE_VTAB",
    "SQLITE_ENABLE_OFFSET_SQL_FUNC",
    "SQLITE_STRICT_SUBTYPE=1",
]

cc_library(
    name = "sqlite3",
    srcs = ["sqlite3.c"],
    hdrs = [
        "sqlite3.h",
        "sqlite3ext.h",
    ],
    defines = _FEATURES,
    includes = ["."],
    # The math functions need libm, which glibc keeps apart from libc.
    linkopts = ["-lm"],
)

cc_library(
    name = "sqlite3_for_shell",
    srcs = ["sqlite3.c"],
    hdrs = [
        "sqlite3.h",
        "sqlite3ext.h",
    ],
    defines = _FEATURES + _SHELL_FEATURES,
    includes = ["."],
    linkopts = ["-lm"],
)
