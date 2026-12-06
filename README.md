# tip

Source builds of the toolchains, binaries, and Wasm modules used by d5.

Builds run from scratch on GitHub-hosted runners with no build cache (`.bazelrc` disables remote and disk caches; CI only caches Bazel's `--repository_cache` for downloaded toolchains). Releases include deterministic tarballs, `SHA256SUMS`, and GitHub build provenance attestations. Go targets compile with the Go toolchain built in this repo (`GOTOOLCHAIN=local`), and WASI targets build offline using the pinned `wasi-sdk`, `cmake`, `ninja`, and `leptonica` in `bazel/toolchains.bzl`.

## Building locally with Bazel

```bash
# Build any target locally using the pinned upstream commits in targets/sources.json
bazel build //targets/buf:linux_amd64
bazel build //targets/tesseract:wasi_wasm32
bazel build //targets/quickjs:wasi_wasm32

# Run smoke tests (executes the built binary or validates WASI imports/exports)
bazel test //targets/buf:smoke //targets/headscale:smoke //targets/restic:smoke \
  //targets/bazel-remote:smoke //targets/pmtiles:smoke \
  //targets/quickjs:smoke //targets/tesseract:smoke
```

## Targets

| Target | Upstream | Track | Build | Platforms |
| --- | --- | --- | --- | --- |
| `go` | `go.googlesource.com/go` | `master` (`GOEXPERIMENT=runtimesecret,runtimefreegc,mapsplitgroup,newinliner`) | `make.bash` | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `lean` | `leanprover/lean4` | pinned tag (`.github/scripts/lean/version`) | verified upstream archive | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `mathlib` | `leanprover-community/mathlib4` | `master` | `lake` | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `t3code` | `pingdotgg/t3code` + d5 patch series | `main` | pnpm + Electron + Apple notarization | `linux/{amd64,arm64}`, `darwin/arm64` |
| `headscale` | `juanfont/headscale` | latest release tag (tip Go) | Bazel (`//targets/headscale`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `restic` | `restic/restic` | latest release tag (tip Go) | Bazel (`//targets/restic`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `buf` | `bufbuild/buf` | latest release tag (tip Go) | Bazel (`//targets/buf`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `bazel-remote` | `buchgr/bazel-remote` | latest release tag (tip Go) | Bazel (`//targets/bazel-remote`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `pmtiles` | `protomaps/go-pmtiles` | latest release tag (tip Go) | Bazel (`//targets/pmtiles`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `protoc` | `protocolbuffers/protobuf` | latest release tag | Bazel (`//targets/protoc`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `tesseract` | `tesseract-ocr/tesseract` + pinned `leptonica` | latest release tag (WASI preview 1 SIMD128 reactor) | Bazel (`//targets/tesseract`) | `wasi/wasm32` |
| `quickjs` | `quickjs-ng/quickjs` | latest release tag (WASI preview 1 reactor) | Bazel (`//targets/quickjs`) | `wasi/wasm32` |
| `ggml` | `ggml-org/llama.cpp` | latest release tag | Bazel (`//targets/ggml`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `mpfr` | GNU MPFR + GMP | latest release tags | Autotools | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `tippecanoe` | `felt/tippecanoe` | latest release tag | Bazel (`//targets/tippecanoe`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |

## Verification

Consumers verify every downloaded archive before pinning or executing it:

```bash
sha256sum -c SHA256SUMS --ignore-missing
gh attestation verify <archive> \
  --repo dominic-r/tip \
  --signer-workflow dominic-r/tip/.github/workflows/<target>.yml
```

## License

The Bazel rules, workflows, build scripts, and patches in this repository are licensed under the [MIT License](LICENSE). Upstream sources retain their respective licenses, which are packaged inside each release archive.
