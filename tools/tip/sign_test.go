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

func TestManifestRequestRelease(t *testing.T) {
	env := map[string]string{"GITHUB_SHA": strings.Repeat("a", 40), "GITHUB_RUN_ID": "7", "GITHUB_RUN_ATTEMPT": "2"}
	dir := t.TempDir()
	writeFile(t, dir, "go1.28.99-d5.20261211.12.linux-amd64.tar.gz", "x")
	files := []string{filepath.Join(dir, "go1.28.99-d5.20261211.12.linux-amd64.tar.gz")}
	for tag, release := range map[string]string{
		"go1.28.99-d5.20261211.12-g24e8bc0b4": "r20261211.12",
		"sqlite-3.55.0-d5.20261211.3":         "r20261211.3",
	} {
		req, err := manifestRequest("go", tag, nil, files, mapEnv(env))
		if err != nil {
			t.Fatal(err)
		}
		if req.Release != release || req.RunID != "7/2" || len(req.Artifacts) != 1 {
			t.Errorf("manifestRequest(%q) = %+v", tag, req)
		}
	}
	if _, err := manifestRequest("go", "go1.28.99", nil, files, mapEnv(env)); err == nil {
		t.Error("a tag without a d5 stamp was accepted")
	}
	if _, err := manifestRequest("llama.cpp", "x-d5.20261211.1", nil, files, mapEnv(env)); err == nil {
		t.Error("a product that is not a d5 label was accepted")
	}
}

func TestSign(t *testing.T) {
	dir := t.TempDir()
	archive := "buf-v1.76.0-d5.20261211.2.linux-arm64.tar.gz"
	writeFile(t, dir, archive, "archive bytes")
	sum, err := fileSHA256(filepath.Join(dir, archive))
	if err != nil {
		t.Fatal(err)
	}
	envelope := json.RawMessage(`{"format":"d5.attestation.v1","sha256":"` + sum + `"}`)

	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/token":
			if r.Header.Get("Authorization") != "bearer request-token" || r.URL.Query().Get("audience") != signingAudience {
				http.Error(w, "bad token request", http.StatusUnauthorized)
				return
			}
			_, _ = io.WriteString(w, `{"value":"oidc"}`)
		case signManifestPath:
			if r.Header.Get("Authorization") != "Bearer oidc" || r.Header.Get("Connect-Protocol-Version") != "1" {
				http.Error(w, "bad sign request", http.StatusUnauthorized)
				return
			}
			var req signManifestRequest
			if err := json.NewDecoder(r.Body).Decode(&req); err != nil || req.Release != "r20261211.2" ||
				len(req.Artifacts) != 1 || req.Artifacts[0].Platform != "linux-arm64" || req.Artifacts[0].SHA256 != sum ||
				req.Artifacts[0].Metadata["tag"] != "buf-v1.76.0-d5.20261211.2-g494aebd61" {
				http.Error(w, "unexpected request", http.StatusBadRequest)
				return
			}
			resp, _ := json.Marshal(map[string]any{
				"manifestId":       "m",
				"manifestEnvelope": []byte(`{"manifest":true}`),
				"artifacts":        []map[string]any{{"file": archive, "sha256": sum, "envelope": []byte(envelope)}},
			})
			_, _ = io.WriteString(w, xssiPrefix+string(resp))
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()

	env := map[string]string{
		"GITHUB_SHA":                     strings.Repeat("b", 40),
		"GITHUB_RUN_ID":                  "1",
		"GITHUB_RUN_ATTEMPT":             "1",
		"ACTIONS_ID_TOKEN_REQUEST_URL":   srv.URL + "/token?api-version=2.0",
		"ACTIONS_ID_TOKEN_REQUEST_TOKEN": "request-token",
	}
	out := filepath.Join(t.TempDir(), "attestations.d5.json")
	if err := sign(srv.URL, "buf", "buf-v1.76.0-d5.20261211.2-g494aebd61", nil, out, []string{filepath.Join(dir, archive)}, mapEnv(env)); err != nil {
		t.Fatal(err)
	}
	data, err := os.ReadFile(out)
	if err != nil {
		t.Fatal(err)
	}
	var got attestations
	if err := json.Unmarshal(data, &got); err != nil {
		t.Fatal(err)
	}
	if string(got.Manifest) != `{"manifest":true}` || string(got.Artifacts[archive]) != string(envelope) {
		t.Errorf("attestations.d5.json = %s", data)
	}
}

func TestCollectAttestationsRefusesStrangers(t *testing.T) {
	req := signManifestRequest{Artifacts: []signArtifact{{File: "a.linux-amd64.tar.gz", SHA256: "1"}}}
	var resp signManifestResponse
	resp.ManifestEnvelope = []byte(`{}`)
	if _, err := collectAttestations(req, resp); err == nil {
		t.Error("an answer missing an archive's envelope was accepted")
	}
	resp.Artifacts = append(resp.Artifacts, struct {
		File     string `json:"file"`
		SHA256   string `json:"sha256"`
		Envelope []byte `json:"envelope"`
	}{File: "a.linux-amd64.tar.gz", SHA256: "2", Envelope: []byte(`{}`)})
	if _, err := collectAttestations(req, resp); err == nil {
		t.Error("an envelope for a different digest was accepted")
	}
}

func mapEnv(m map[string]string) func(string) string { return func(k string) string { return m[k] } }

func writeFile(t *testing.T, dir, name, content string) {
	t.Helper()
	if err := os.WriteFile(filepath.Join(dir, name), []byte(content), 0o644); err != nil {
		t.Fatal(err)
	}
}
