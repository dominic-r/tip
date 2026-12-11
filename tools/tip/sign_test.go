package main

import (
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestPlatformOf(t *testing.T) {
	var overrides platformFlag
	if err := overrides.Set("T3-Code-*=darwin-arm64"); err != nil {
		t.Fatal(err)
	}
	for name, want := range map[string]string{
		"go1.28.99-d5.20261211.2.linux-amd64.tar.gz":             "linux-amd64",
		"quickjs-v0.18.0-d5.20261211.2.wasi-wasm32.tar.gz":       "wasi-wasm32",
		"t3-0.1.16-d5.20261211.3-linux-x64.tar.gz":               "linux-amd64",
		"T3-Code-0.1.16-d5.20261211.3-arm64.dmg.blockmap":        "darwin-arm64",
		"mpfr-4.2.2-gmp-6.3.0-d5.20261211.1.darwin-arm64.tar.gz": "darwin-arm64",
		"mathlib-v4.26.0-d5.20261211.1.linux-amd64.part2.tar.gz": "linux-amd64",
	} {
		got, err := platformOf(name, overrides)
		if err != nil || got != want {
			t.Errorf("platformOf(%q) = %q, %v; want %q", name, got, err, want)
		}
	}
	if _, err := platformOf("x.linux-amd64.darwin-arm64.tar.gz", nil); err == nil {
		t.Error("platformOf accepted a name holding two platforms")
	}
	if _, err := platformOf("latest-mac.yml", nil); err == nil {
		t.Error("platformOf(latest-mac.yml) with no --platform succeeded")
	}
	if err := overrides.Set("x=Linux AMD64"); err == nil {
		t.Error("--platform accepted a platform that is not a label")
	}
}

func TestManifestRequest(t *testing.T) {
	dir := t.TempDir()
	writeFile(t, dir, "llama.cpp-b13186-d5.20261211.12.linux-amd64.tar.gz", "x")
	files := []string{filepath.Join(dir, "llama.cpp-b13186-d5.20261211.12.linux-amd64.tar.gz")}
	env := workflowEnv("ggml")
	for tag, release := range map[string]string{
		"llama.cpp-b13186-d5.20261211.12-gd3178706c": "r20261211.12",
		"sqlite-3.55.0-d5.20261211.3":                "r20261211.3",
	} {
		req, err := manifestRequest(tag, nil, files, mapEnv(env))
		if err != nil {
			t.Fatal(err)
		}
		if req.Release != release || req.RunID != "7/2" || len(req.Artifacts) != 1 || req.Artifacts[0].Product != "tip-ggml" {
			t.Errorf("manifestRequest(%q) = %+v", tag, req)
		}
	}
	if _, err := manifestRequest("go1.28.99", nil, files, mapEnv(env)); err == nil {
		t.Error("a tag without a d5 stamp was accepted")
	}
	for _, ref := range []string{"", "dominic-r/tip/.github/workflows/ggml.yaml@refs/heads/main", "dominic-r/tip/ggml.yml@refs/heads/main"} {
		env["GITHUB_WORKFLOW_REF"] = ref
		if _, err := manifestRequest("x-d5.20261211.1", nil, files, mapEnv(env)); err == nil {
			t.Errorf("GITHUB_WORKFLOW_REF %q was accepted", ref)
		}
	}
}

func TestSign(t *testing.T) {
	dir := t.TempDir()
	archive := "quickjs-v0.18.0-d5.20261211.2.wasi-wasm32.tar.gz"
	writeFile(t, dir, archive, "archive bytes")
	sum, err := fileSHA256(filepath.Join(dir, archive))
	if err != nil {
		t.Fatal(err)
	}
	envelope := `{"format":"d5.manifest-attestation.v1","artifacts":[{"file":"` + archive + `","sha256":"` + sum + `"}]}` + "\n"

	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/token":
			if r.Header.Get("Authorization") != "bearer request-token" || r.URL.Query().Get("audience") != signingAudience {
				http.Error(w, "bad token request", http.StatusUnauthorized)
				return
			}
			_, _ = io.WriteString(w, `{"value":"oidc"}`)
		case signManifestPath:
			var req signManifestRequest
			if r.Header.Get("Authorization") != "Bearer oidc" || r.Header.Get("Connect-Protocol-Version") != "1" ||
				json.NewDecoder(r.Body).Decode(&req) != nil || req.Release != "r20261211.2" || len(req.Artifacts) != 1 ||
				req.Artifacts[0] != (signArtifact{Product: "tip-quickjs", File: archive, Platform: "wasi-wasm32", SHA256: sum}) {
				http.Error(w, "unexpected request", http.StatusBadRequest)
				return
			}
			resp, _ := json.Marshal(map[string]any{"manifestEnvelope": []byte(envelope)})
			_, _ = io.WriteString(w, xssiPrefix+string(resp))
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()

	env := workflowEnv("quickjs")
	env["ACTIONS_ID_TOKEN_REQUEST_URL"] = srv.URL + "/token?api-version=2.0"
	env["ACTIONS_ID_TOKEN_REQUEST_TOKEN"] = "request-token"
	out := filepath.Join(t.TempDir(), "attestation.d5.json")
	if err := sign(srv.URL, "quickjs-v0.18.0-d5.20261211.2-gd7215b0ad", nil, out, []string{filepath.Join(dir, archive)}, mapEnv(env)); err != nil {
		t.Fatal(err)
	}
	data, err := os.ReadFile(out)
	if err != nil {
		t.Fatal(err)
	}
	if string(data) != envelope {
		t.Errorf("attestation.d5.json = %q, want the envelope unchanged", data)
	}
}

func TestCheckManifest(t *testing.T) {
	req := signManifestRequest{Artifacts: []signArtifact{{File: "a.linux-amd64.tar.gz", SHA256: "1"}, {File: "b.linux-arm64.tar.gz", SHA256: "2"}}}
	entry := func(file, sum string) string { return `{"file":"` + file + `","sha256":"` + sum + `"}` }
	manifest := func(entries ...string) []byte { return []byte(`{"artifacts":[` + strings.Join(entries, ",") + `]}`) }
	if err := checkManifest(req, manifest(entry("b.linux-arm64.tar.gz", "2"), entry("a.linux-amd64.tar.gz", "1"))); err != nil {
		t.Errorf("a manifest of exactly the release's files was refused: %v", err)
	}
	for name, envelope := range map[string][]byte{
		"missing file":   manifest(entry("a.linux-amd64.tar.gz", "1")),
		"extra file":     manifest(entry("a.linux-amd64.tar.gz", "1"), entry("b.linux-arm64.tar.gz", "2"), entry("c.linux-arm64.tar.gz", "3")),
		"wrong sum":      manifest(entry("a.linux-amd64.tar.gz", "1"), entry("b.linux-arm64.tar.gz", "9")),
		"duplicate file": manifest(entry("a.linux-amd64.tar.gz", "1"), entry("a.linux-amd64.tar.gz", "1"), entry("b.linux-arm64.tar.gz", "2")),
		"not JSON":       []byte("not json"),
	} {
		if err := checkManifest(req, envelope); err == nil {
			t.Errorf("checkManifest accepted a manifest with a %s", name)
		}
	}
}

// workflowEnv is a GitHub Actions environment of run 7, attempt 2, of tip's <workflow>.yml on main.
func workflowEnv(workflow string) map[string]string {
	return map[string]string{
		"GITHUB_SHA":          strings.Repeat("a", 40),
		"GITHUB_RUN_ID":       "7",
		"GITHUB_RUN_ATTEMPT":  "2",
		"GITHUB_WORKFLOW_REF": "dominic-r/tip/.github/workflows/" + workflow + ".yml@refs/heads/main",
	}
}

func mapEnv(m map[string]string) func(string) string { return func(k string) string { return m[k] } }

func writeFile(t *testing.T, dir, name, content string) {
	t.Helper()
	if err := os.WriteFile(filepath.Join(dir, name), []byte(content), 0o644); err != nil {
		t.Fatal(err)
	}
}
