package main

import (
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
	"time"
)

var resolveDate = time.Date(2026, 12, 11, 9, 0, 0, 0, time.UTC)

func TestParseSqliteDownload(t *testing.T) {
	// sqlite.org/download.html as served on 2026-12-11.
	page, err := os.ReadFile("testdata/resolve/sqlite_download.html")
	if err != nil {
		t.Fatal(err)
	}
	got, err := parseSqliteDownload(page)
	if err != nil {
		t.Fatal(err)
	}
	want := sqliteRelease{
		version: "3.55.0",
		path:    "2026/sqlite-amalgamation-3550000.zip",
		sha3:    "d1ae05ff834bde94ce8d795034d3727ea12fae09711b96703539ba580b824214",
	}
	if got != want {
		t.Errorf("parseSqliteDownload = %+v, want %+v", got, want)
	}

	if _, err := parseSqliteDownload([]byte(strings.ReplaceAll(string(page), "amalgamation", "amalg"))); err == nil {
		t.Error("parseSqliteDownload of a page without the amalgamation succeeded")
	}
}

func TestModuleVersions(t *testing.T) {
	module, err := os.ReadFile("testdata/resolve/MODULE.bazel.snippet")
	if err != nil {
		t.Fatal(err)
	}
	got := moduleVersions(module)
	for name, want := range map[string]string{"gmp": "6.3.0.bcr.5", "mpfr": "4.2.2.bcr.5", "rules_go": "0.65.0"} {
		if got[name] != want {
			t.Errorf("moduleVersions()[%q] = %q, want %q", name, got[name], want)
		}
	}
}

// fakeUpstreams serves sqlite.org and the GitHub API from files, and answers matching-refs from tags.
func fakeUpstreams(t *testing.T, files map[string][]byte, tags []string) {
	t.Helper()
	const refs = "/repos/dominic-r/tip/git/matching-refs/tags/"
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if prefix, ok := strings.CutPrefix(r.URL.Path, refs); ok {
			if r.Header.Get("Authorization") != "Bearer test-token" {
				http.Error(w, "no token", http.StatusUnauthorized)
				return
			}
			var out []string
			for _, tag := range tags {
				if strings.HasPrefix(tag, prefix) {
					out = append(out, fmt.Sprintf(`{"ref": "refs/tags/%s"}`, tag))
				}
			}
			fmt.Fprintf(w, "[%s]", strings.Join(out, ","))
			return
		}
		if body, ok := files[r.URL.Path]; ok {
			w.Write(body)
			return
		}
		http.NotFound(w, r)
	}))
	t.Cleanup(srv.Close)
	for _, v := range []*string{&sqliteSite, &githubAPI} {
		old := *v
		*v = srv.URL
		t.Cleanup(func() { *v = old })
	}
	t.Setenv("GITHUB_REPOSITORY", "dominic-r/tip")
	t.Setenv("GH_TOKEN", "test-token")
}

func TestResolveSqlite(t *testing.T) {
	zip := []byte("an amalgamation zip")
	h := newSHA3_256()
	h.Write(zip)
	sha3 := hex.EncodeToString(h.Sum(nil))
	sum := sha256.Sum256(zip)
	page := func(hash string) []byte {
		return []byte("<pre>\nPRODUCT,3.55.0,2026/sqlite-src-3550000.zip,1," + strings.Repeat("0", 64) +
			"\nPRODUCT,3.55.0,2026/sqlite-amalgamation-3550000.zip,19," + hash + "\n</pre>\n")
	}
	tags := []string{"sqlite-3.55.0-d5.20261211.1", "sqlite-3.55.0-d5.20261211.2", "sqlite-3.55.0-d5.20261210.1"}

	t.Run("listed hash", func(t *testing.T) {
		fakeUpstreams(t, map[string][]byte{
			"/download.html":                        page(sha3),
			"/2026/sqlite-amalgamation-3550000.zip": zip,
		}, tags)
		got, err := resolveSqlite(resolveDate)
		if err != nil {
			t.Fatal(err)
		}
		want := [][2]string{
			{"sqlite", "3.55.0"},
			{"url", sqliteSite + "/2026/sqlite-amalgamation-3550000.zip"},
			{"sha256", hex.EncodeToString(sum[:])},
			{"version", "sqlite-3.55.0-d5.20261211.3"},
			{"tag", "sqlite-3.55.0-d5.20261211.3"},
		}
		if !slices.Equal(got, want) {
			t.Errorf("resolveSqlite = %q, want %q", got, want)
		}
	})

	t.Run("other hash", func(t *testing.T) {
		fakeUpstreams(t, map[string][]byte{
			"/download.html":                        page(strings.Repeat("ab", 32)),
			"/2026/sqlite-amalgamation-3550000.zip": zip,
		}, tags)
		_, err := resolveSqlite(resolveDate)
		if err == nil || !strings.Contains(err.Error(), "sqlite.org lists "+strings.Repeat("ab", 32)) {
			t.Errorf("resolveSqlite of a zip with another SHA3-256 = %v, want a hash mismatch", err)
		}
	})
}

func TestResolveMpfr(t *testing.T) {
	module, err := os.ReadFile("testdata/resolve/MODULE.bazel.snippet")
	if err != nil {
		t.Fatal(err)
	}
	dir := t.TempDir()
	if err := os.WriteFile(filepath.Join(dir, "MODULE.bazel"), module, 0o644); err != nil {
		t.Fatal(err)
	}
	t.Setenv("BUILD_WORKSPACE_DIRECTORY", dir)

	for _, tc := range []struct {
		name string
		tags []string
		want [][2]string
	}{
		{"new versions", []string{"mpfr-4.2.2.bcr.4-gmp-6.3.0.bcr.5-d5.20261201.1"}, [][2]string{
			{"mpfr", "4.2.2.bcr.5"},
			{"gmp", "6.3.0.bcr.5"},
			{"version", "mpfr-4.2.2.bcr.5-gmp-6.3.0.bcr.5-d5.20261211.1"},
			{"tag", "mpfr-4.2.2.bcr.5-gmp-6.3.0.bcr.5-d5.20261211.1"},
			{"skip", "false"},
		}},
		{"released", []string{"mpfr-4.2.2.bcr.5-gmp-6.3.0.bcr.5-d5.20261201.1"}, [][2]string{
			{"mpfr", "4.2.2.bcr.5"},
			{"gmp", "6.3.0.bcr.5"},
			{"version", "mpfr-4.2.2.bcr.5-gmp-6.3.0.bcr.5-d5.20261211.1"},
			{"tag", "mpfr-4.2.2.bcr.5-gmp-6.3.0.bcr.5-d5.20261211.1"},
			{"skip", "true"},
		}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			fakeUpstreams(t, nil, tc.tags)
			got, err := resolveMpfr(resolveDate)
			if err != nil {
				t.Fatal(err)
			}
			if !slices.Equal(got, tc.want) {
				t.Errorf("resolveMpfr = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestResolveLean(t *testing.T) {
	sum := func(c string) string { return strings.Repeat(c, 64) }
	release := `{"assets": [
		{"name": "lean-4.36.0-linux.tar.zst", "digest": "sha256:` + sum("1") + `"},
		{"name": "lean-4.36.0-linux.zip", "digest": "sha256:` + sum("9") + `"},
		{"name": "lean-4.36.0-linux_aarch64.tar.zst", "digest": "sha256:` + sum("2") + `"},
		{"name": "lean-4.36.0-darwin.tar.zst", "digest": "sha256:` + sum("3") + `"},
		{"name": "lean-4.36.0-darwin_aarch64.tar.zst", "digest": "sha256:` + sum("4") + `"}
	]}`
	want := [][2]string{{"sha256s", `{"lean-4.36.0-darwin.tar.zst":"` + sum("3") +
		`","lean-4.36.0-darwin_aarch64.tar.zst":"` + sum("4") +
		`","lean-4.36.0-linux.tar.zst":"` + sum("1") +
		`","lean-4.36.0-linux_aarch64.tar.zst":"` + sum("2") + `"}`}}

	for _, tc := range []struct {
		name, release, pins, wantErr string
	}{
		{"pinned", release, `{"lean-4.36.0-linux.tar.zst": "` + sum("1") + `"}`, ""},
		{"not pinned", release, `{"lean-4.35.0-linux.tar.zst": "` + sum("8") + `"}`, ""},
		{"replaced", release, `{"lean-4.36.0-linux.tar.zst": "` + sum("8") + `"}`, "pins " + sum("8")},
		{"no asset", strings.Replace(release, "darwin_aarch64.tar.zst", "darwin_aarch64.tar.gz", 1), `{}`,
			"no SHA-256 digest for lean-4.36.0-darwin_aarch64.tar.zst"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			dir := t.TempDir()
			lean := filepath.Join(dir, "targets", "lean")
			if err := os.MkdirAll(lean, 0o755); err != nil {
				t.Fatal(err)
			}
			for name, data := range map[string]string{"version": "v4.36.0\n", "sha256.json": tc.pins} {
				if err := os.WriteFile(filepath.Join(lean, name), []byte(data), 0o644); err != nil {
					t.Fatal(err)
				}
			}
			t.Setenv("BUILD_WORKSPACE_DIRECTORY", dir)
			fakeUpstreams(t, map[string][]byte{"/repos/leanprover/lean4/releases/tags/v4.36.0": []byte(tc.release)}, nil)

			got, err := resolveLean()
			if tc.wantErr != "" {
				if err == nil || !strings.Contains(err.Error(), tc.wantErr) {
					t.Errorf("resolveLean = %v, want an error containing %q", err, tc.wantErr)
				}
				return
			}
			if err != nil {
				t.Fatal(err)
			}
			if !slices.Equal(got, want) {
				t.Errorf("resolveLean = %q, want %q", got, want)
			}
		})
	}
}
