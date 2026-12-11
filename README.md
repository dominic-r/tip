# tip

| Target | Upstream | Track | Build | Platforms |
| --- | --- | --- | --- | --- |
| `go` | `go.googlesource.com/go` | `master` (`GOEXPERIMENT=runtimesecret,runtimefreegc,mapsplitgroup,newinliner`) | Bazel (`//targets/go`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `lean` | `leanprover/lean4` | pinned tag (`targets/lean/version`) | Bazel (`//targets/lean`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `mathlib` | `leanprover-community/mathlib4` | pinned tag (`targets/lean/version`) | Bazel (`//targets/mathlib:build`) | `linux/amd64` |
| `t3code` | `pingdotgg/t3code` + `targets/t3code/patches` | `main` | Bazel (`//targets/t3code:apply_patches`) + pnpm + Electron | `linux/{amd64,arm64}`, `darwin/arm64` |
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

### Verification

```bash
sha256sum -c SHA256SUMS --ignore-missing
gh attestation verify <archive> \
  --repo dominic-r/tip \
  --signer-workflow dominic-r/tip/.github/workflows/<target>.yml
```

### License

The Bazel rules, workflows, build scripts, and patches in this repository are licensed under the [MIT License](LICENSE). Upstream sources retain their respective licenses, which are packaged inside each release archive.
