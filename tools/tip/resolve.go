package main

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"time"
)

// Overridden by tests.
var (
	sqliteSite = "https://www.sqlite.org"
	githubAPI  = "https://api.github.com"
)

func runResolve(args []string) int {
	if len(args) != 1 {
		usage()
	}
	var out [][2]string
	var err error
	switch args[0] {
	case "sqlite":
		out, err = resolveSqlite(time.Now().UTC())
	case "mpfr":
		out, err = resolveMpfr(time.Now().UTC())
	case "lean":
		out, err = resolveLean()
	default:
		fmt.Fprintf(os.Stderr, "tip resolve: unknown target %q; use sqlite, mpfr or lean\n", args[0])
		return 2
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, "tip resolve:", err)
		return 1
	}
	for _, kv := range out {
		fmt.Printf("%s=%s\n", kv[0], kv[1])
	}
	return 0
}

// A line of the machine-readable table on sqlite.org/download.html, for the amalgamation zip.
var sqliteProduct = regexp.MustCompile(
	`(?m)^PRODUCT,([0-9]+\.[0-9]+\.[0-9]+),([0-9]{4}/sqlite-amalgamation-[0-9]+\.zip),[0-9]+,([0-9a-f]{64})$`)

type sqliteRelease struct {
	version, path, sha3 string
}

// parseSqliteDownload reads the newest amalgamation release from sqlite.org's download page.
func parseSqliteDownload(page []byte) (sqliteRelease, error) {
	m := sqliteProduct.FindSubmatch(page)
	if m == nil {
		return sqliteRelease{}, errors.New("sqlite.org/download.html lists no sqlite-amalgamation-*.zip PRODUCT line")
	}
	return sqliteRelease{version: string(m[1]), path: string(m[2]), sha3: string(m[3])}, nil
}

// resolveSqlite names the newest sqlite amalgamation and its SHA-256, after checking it against the SHA3-256 that
// sqlite.org lists.
func resolveSqlite(now time.Time) ([][2]string, error) {
	page, err := fetch(sqliteSite+"/download.html", "")
	if err != nil {
		return nil, err
	}
	rel, err := parseSqliteDownload(page)
	if err != nil {
		return nil, err
	}
	url := sqliteSite + "/" + rel.path
	zip, err := fetch(url, "")
	if err != nil {
		return nil, err
	}
	h := newSHA3_256()
	h.Write(zip)
	if got := hex.EncodeToString(h.Sum(nil)); got != rel.sha3 {
		return nil, fmt.Errorf("%s has SHA3-256 %s, sqlite.org lists %s", url, got, rel.sha3)
	}
	sum := sha256.Sum256(zip)
	version, err := nextVersion(fmt.Sprintf("sqlite-%s-d5.%s", rel.version, now.Format("20060102")))
	if err != nil {
		return nil, err
	}
	return [][2]string{
		{"sqlite", rel.version},
		{"url", url},
		{"sha256", hex.EncodeToString(sum[:])},
		{"version", version},
		{"tag", version},
	}, nil
}

// bazel_dep(name = "<name>", version = "<version>"), as buildifier formats it.
var bazelDep = regexp.MustCompile(`bazel_dep\(\s*name\s*=\s*"([^"]+)",\s*version\s*=\s*"([^"]+)"`)

// moduleVersions returns the version of each bazel_dep in a MODULE.bazel.
func moduleVersions(module []byte) map[string]string {
	deps := map[string]string{}
	for _, m := range bazelDep.FindAllSubmatch(module, -1) {
		deps[string(m[1])] = string(m[2])
	}
	return deps
}

// resolveMpfr names a release of the BCR gmp and mpfr modules MODULE.bazel pins, and skips one already released.
func resolveMpfr(now time.Time) ([][2]string, error) {
	module, err := os.ReadFile(filepath.Join(os.Getenv("BUILD_WORKSPACE_DIRECTORY"), "MODULE.bazel"))
	if err != nil {
		return nil, fmt.Errorf("%w (run through bazel run, which sets BUILD_WORKSPACE_DIRECTORY)", err)
	}
	deps := moduleVersions(module)
	mpfr, gmp := deps["mpfr"], deps["gmp"]
	if mpfr == "" || gmp == "" {
		return nil, errors.New("MODULE.bazel has no bazel_dep for both gmp and mpfr")
	}
	prefix := fmt.Sprintf("mpfr-%s-gmp-%s-", mpfr, gmp)
	released, err := countTags(prefix)
	if err != nil {
		return nil, err
	}
	version, err := nextVersion(prefix + "d5." + now.Format("20060102"))
	if err != nil {
		return nil, err
	}
	return [][2]string{
		{"mpfr", mpfr},
		{"gmp", gmp},
		{"version", version},
		{"tag", version},
		{"skip", fmt.Sprint(released > 0)},
	}, nil
}

// The platform suffixes of the Lean release assets tip packages, lean-<version>-<suffix>.tar.zst; _LEAN_ASSETS in
// bazel/upstream.bzl maps them to tip's platforms.
var leanAssetSuffixes = []string{"linux", "linux_aarch64", "darwin", "darwin_aarch64"}

// resolveLean reads the SHA-256 of each Lean release asset for the tag in targets/lean/version from GitHub's release
// record, and checks it against targets/lean/sha256.json: a different SHA-256 for the same asset name means upstream
// replaced the asset, which fails; an asset the file lacks, such as after a version bump, only warns.
func resolveLean() ([][2]string, error) {
	dir := filepath.Join(os.Getenv("BUILD_WORKSPACE_DIRECTORY"), "targets", "lean")
	version, err := os.ReadFile(filepath.Join(dir, "version"))
	if err != nil {
		return nil, fmt.Errorf("%w (run through bazel run, which sets BUILD_WORKSPACE_DIRECTORY)", err)
	}
	tag := strings.TrimSpace(string(version))
	data, err := os.ReadFile(filepath.Join(dir, "sha256.json"))
	if err != nil {
		return nil, err
	}
	var pins map[string]string
	if err := json.Unmarshal(data, &pins); err != nil {
		return nil, fmt.Errorf("targets/lean/sha256.json: %w", err)
	}

	body, err := fetch(githubAPI+"/repos/leanprover/lean4/releases/tags/"+tag, os.Getenv("GH_TOKEN"))
	if err != nil {
		return nil, err
	}
	var release struct {
		Assets []struct{ Name, Digest string }
	}
	if err := json.Unmarshal(body, &release); err != nil {
		return nil, fmt.Errorf("leanprover/lean4 release %s: %w", tag, err)
	}
	digests := map[string]string{}
	for _, a := range release.Assets {
		digests[a.Name] = a.Digest
	}

	sums := map[string]string{}
	var missing []string
	for _, suffix := range leanAssetSuffixes {
		name := fmt.Sprintf("lean-%s-%s.tar.zst", strings.TrimPrefix(tag, "v"), suffix)
		sum, ok := strings.CutPrefix(digests[name], "sha256:")
		if !ok || len(sum) != 64 {
			return nil, fmt.Errorf("leanprover/lean4 release %s has no SHA-256 digest for %s", tag, name)
		}
		switch pin := pins[name]; pin {
		case sum:
		case "":
			missing = append(missing, name)
		default:
			return nil, fmt.Errorf("leanprover/lean4 release %s records SHA-256 %s for %s, targets/lean/sha256.json pins %s: "+
				"find out why upstream replaced the asset before changing the pin", tag, sum, name, pin)
		}
		sums[name] = sum
	}
	// json.Marshal writes map keys sorted, so the line is stable.
	line, err := json.Marshal(sums)
	if err != nil {
		return nil, err
	}
	if len(missing) > 0 {
		pretty, _ := json.MarshalIndent(sums, "", "  ")
		fmt.Fprintf(os.Stderr, "tip resolve: targets/lean/sha256.json has no %s; for local builds, write it as:\n%s\n",
			strings.Join(missing, ", "), pretty)
	}
	return [][2]string{{"sha256s", string(line)}}, nil
}

// nextVersion returns base.<n>, n one more than the tags already named base.<something>.
func nextVersion(base string) (string, error) {
	n, err := countTags(base + ".")
	if err != nil {
		return "", err
	}
	return fmt.Sprintf("%s.%d", base, n+1), nil
}

// countTags counts the tags of GITHUB_REPOSITORY that start with prefix.
func countTags(prefix string) (int, error) {
	repo, token := os.Getenv("GITHUB_REPOSITORY"), os.Getenv("GH_TOKEN")
	if repo == "" || token == "" {
		return 0, errors.New("GITHUB_REPOSITORY and GH_TOKEN must be set")
	}
	body, err := fetch(fmt.Sprintf("%s/repos/%s/git/matching-refs/tags/%s", githubAPI, repo, prefix), token)
	if err != nil {
		return 0, err
	}
	var refs []struct{ Ref string }
	if err := json.Unmarshal(body, &refs); err != nil {
		return 0, fmt.Errorf("GitHub matching-refs for %s: %w", prefix, err)
	}
	return len(refs), nil
}

// fetch GETs url, retrying network errors and 5xx answers, and sends token as a bearer token when set.
func fetch(url, token string) ([]byte, error) {
	var err error
	for attempt := range 4 {
		if attempt > 0 {
			time.Sleep(time.Duration(attempt) * 5 * time.Second)
		}
		var body []byte
		var retry bool
		body, retry, err = get(url, token)
		if err == nil || !retry {
			return body, err
		}
	}
	return nil, err
}

func get(url, token string) (body []byte, retry bool, err error) {
	req, err := http.NewRequest(http.MethodGet, url, nil)
	if err != nil {
		return nil, false, err
	}
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	resp, err := (&http.Client{Timeout: 2 * time.Minute}).Do(req)
	if err != nil {
		return nil, true, err
	}
	defer resp.Body.Close()
	body, err = io.ReadAll(resp.Body)
	if err != nil {
		return nil, true, err
	}
	if resp.StatusCode != http.StatusOK {
		return nil, resp.StatusCode >= 500, fmt.Errorf("GET %s: %s", url, resp.Status)
	}
	return body, false, nil
}
