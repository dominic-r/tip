# tip

Automated, attested source builds of toolchains, infrastructure binaries, WebAssembly modules, and patched applications used across d5.

Every release artifact is built cleanly from upstream source on GitHub-hosted runners with no cross-run build cache, summed in `SHA256SUMS`, attested with GitHub Build Provenance (`actions/attest-build-provenance`), and tagged on a signed commit on `main`. Go targets compile with this repository's own attested Go toolchain (`.github/actions/setup-tip-go`, `GOTOOLCHAIN=local`).

## Targets

| Target | Upstream | Track | Platforms |
| --- | --- | --- | --- |
| `go` | `go.googlesource.com/go` | `master` (`GOEXPERIMENT=runtimesecret,runtimefreegc,mapsplitgroup,newinliner`) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `lean` | `leanprover/lean4` | `master` | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `mathlib` | `leanprover-community/mathlib4` | `master` | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `t3code` | `pingdotgg/t3code` + d5 patch series | `main` | `linux/{amd64,arm64}`, `darwin/arm64` |
| `headscale` | `juanfont/headscale` | latest release tag (built with tip Go) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `restic` | `restic/restic` | latest release tag (built with tip Go) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `buf` | `bufbuild/buf` | latest release tag (built with tip Go) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `bazel-remote` | `buchgr/bazel-remote` | latest release tag (built with tip Go) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `pmtiles` | `protomaps/go-pmtiles` | latest release tag (built with tip Go) | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `protoc` | `protocolbuffers/protobuf` | latest release tag | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `tesseract` | `tesseract-ocr/tesseract` + `DanBloomberg/leptonica` | latest release tags (WASI preview 1 SIMD128 reactor) | `wasi/wasm32` |
| `quickjs` | `quickjs-ng/quickjs` | latest release tag (WASI preview 1 reactor) | `wasi/wasm32` |
| `ggml` | `ggml-org/llama.cpp` | latest release tag | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `mpfr` | GNU MPFR + GMP | latest release tags | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |
| `tippecanoe` | `felt/tippecanoe` | latest release tag | `linux/{amd64,arm64}`, `darwin/{amd64,arm64}` |

## Verification

Consumers verify every downloaded archive before pinning or executing it:

```bash
sha256sum -c SHA256SUMS --ignore-missing
gh attestation verify <archive> \
  --repo dominic-r/tip \
  --signer-workflow dominic-r/tip/.github/workflows/<target>.yml
```

## License

The workflows, build scripts, and patches in this repository are licensed under the [MIT License](LICENSE). Upstream sources retain their respective licenses, which are packaged inside each release archive.
