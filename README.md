# tip

| Target | Upstream | Track | Build | Platforms |
| --- | --- | --- | --- | --- |
| `go` | `golang/go` | `master` (`GOEXPERIMENT=runtimesecret,runtimefreegc,mapsplitgroup,newinliner`) | Bazel (`//targets/go`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `lean` | `leanprover/lean4` | pinned tag (`targets/lean/version`) | Bazel (`//targets/lean`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `mathlib` | `leanprover-community/mathlib4` | pinned tag (`targets/lean/version`) | Bazel (`//targets/mathlib:parts`) | `linux/amd64` |
| `t3code` | `pingdotgg/t3code` + `targets/t3code/patches` | `main` | workflow (`git apply`, then pnpm and Electron) | `linux/{amd64,arm64}`, `darwin/arm64` |
| `headscale` | `juanfont/headscale` | latest release tag (tip Go) | Bazel (`//targets/headscale`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `restic` | `restic/restic` | latest release tag (tip Go) | Bazel (`//targets/restic`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `buf` | `bufbuild/buf` | latest release tag (tip Go) | Bazel (`//targets/buf`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `bazel-remote` | `buchgr/bazel-remote` | latest release tag (tip Go) | Bazel (`//targets/bazel-remote`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `pmtiles` | `protomaps/go-pmtiles` | latest release tag (tip Go) | Bazel (`//targets/pmtiles`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `protoc` | `protocolbuffers/protobuf` | latest release tag | Bazel (`//targets/protoc`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `tesseract` | `tesseract-ocr/tesseract` + pinned `leptonica` | latest release tag (WASI preview 1 SIMD128 reactor) | Bazel (`//targets/tesseract`) | `wasi/wasm32` |
| `quickjs` | `quickjs-ng/quickjs` | latest release tag (WASI preview 1 reactor) | Bazel (`//targets/quickjs`) | `wasi/wasm32` |
| `ggml` | `ggml-org/llama.cpp` | latest release tag | Bazel (`//targets/ggml`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `mpfr` | GNU MPFR + GMP (BCR `mpfr` and `gmp` modules) | versions pinned in `MODULE.bazel` | Bazel (`//targets/mpfr`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `sqlite` | `sqlite.org` amalgamation | latest release | Bazel (`//targets/sqlite`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `tippecanoe` | `felt/tippecanoe` | latest release tag | Bazel (`//targets/tippecanoe`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |

### Toolchains

Bazel builds every target but `t3code` with tools it downloads by SHA-256 or BCR version, or builds itself:

| Toolchain | Pinned in | Builds |
| --- | --- | --- |
| zig 0.15.2 (clang 20.1.2): glibc 2.41 on Linux, macOS 13.0 | `hermetic_cc_toolchain` 4.3.0 | C and C++ for the four native platforms, and exec-platform tools |
| Xcode 16.4 (`apple_support` 2.13.0) | `.bazelrc` | `ggml` on macOS, for Metal and Accelerate |
| wasi-sdk 34 | `bazel/toolchains.bzl` | `quickjs`, `tesseract` (WASI preview 1) |
| tip's own Go release (`@tip_go`) | `bazel/toolchains.bzl` | the Go targets, the bootstrap of `go`, `//tools/tip` |
| cmake 3.31.12, ninja 1.12.1 | `rules_foreign_cc` 0.17.0 | `protoc`, `ggml`, `quickjs`, `tesseract` |
| Lean's upstream release | `targets/lean/version`, `targets/lean/sha256.json` | `lean`, `mathlib` |

`.bazelrc` sets `--incompatible_strict_action_env`: actions get no host variable but
`PATH=/bin:/usr/bin:/usr/local/bin`.

### Accepted exceptions

What a build reads beyond pinned inputs:

1. `rules_foreign_cc`'s scripts run bash, coreutils, `find` and `sed` from the runner's `PATH`, and Python tools such
   as `rules_pkg`'s `build_tar` start through its bash.
2. Go targets download modules through the Go module proxy, checked against each upstream's `go.sum`.
3. `mathlib`'s `lake build` clones its dependencies with the runner's git, at the commits its `lake-manifest.json`
   pins.
4. `protoc`'s CMake build clones abseil with the runner's git, at the tag protobuf's `version.json` names.
5. `ggml` on macOS builds with the runner's Xcode. `t3code` builds in its workflow with node, Vite+ and Electron, after
   `git apply` of `targets/t3code/patches`; it bundles `t3-helper` pinned by release and SHA-256.
6. Workflow steps (checkout, version resolution, release, notification) use the runner's git, gh, curl
   and jq.
7. wasi-sdk's Linux clang loads the runner's `libtinfo.so.6` and `libstdc++.so.6`.

Upstream source trees are GitHub archives named by commit; Bazel does not pin their SHA-256.

On NixOS, where `/usr/bin` holds only `env`, local builds need the runner's share of these on the command line:
`--action_env=PATH=` with bash, coreutils, findutils, sed and git, and `--action_env=NIX_LD_LIBRARY_PATH=` with
nix-ld's libraries and ncurses (for wasi-sdk's clang).

### Verification

Each release carries `SHA256SUMS` and `attestation.d5.json`, a manifest signed by `signing.d5apis.ca` (ML-DSA-65,
format `d5.manifest-attestation.v1`) that lists every file of the release with its SHA-256.

- Who can get one signed: a job of this repository on `main`, in the `release` environment (deployable from `main`
  only), naming only `tip-*` products.
- What the service records from the job's GitHub OIDC token, not from what the job sends: the commit, the run, and the
  workflow (`builder_ref`).
- What d5source's `tip-updater` adds before it pins a release: the tag's commit is on `main` and signed by the owner's
  SSH key, the manifest verifies against the pinned key and names exactly the files `SHA256SUMS` lists, and every
  downloaded archive matches its sum.
- What nothing proves: that a build was clean. The service sees only the sums the release job sends; the archives
  come from build jobs that run upstream build code.

There is no public verifier; d5source's `tip-updater` is the one that checks these.

```bash
sha256sum -c SHA256SUMS --ignore-missing
```

### License

The Bazel rules, the `tip` tool, workflows and patches in this repository are licensed under the [MIT License](LICENSE). Upstream sources retain their respective licenses, which are packaged inside each release archive.
