package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"time"
)

// signingAudience is the audience of the GitHub OIDC token signing.d5apis.ca accepts as tip's release identity.
const signingAudience = "https://signing.d5apis.ca"

// signManifestPath is SignManifest's Connect route; base/server mounts each service under its API version.
const signManifestPath = "/v1internal/d5.signing.v1internal.SigningService/SignManifest"

// xssiPrefix is what base/server writes before every JSON response, so a browser cannot run one as a script.
const xssiPrefix = ")]}'\n"

var (
	// stampPattern finds the d5.YYYYMMDD.N stamp in a tip tag, which becomes the attestation's release rYYYYMMDD.N.
	stampPattern = regexp.MustCompile(`-d5\.([0-9]{8})\.([1-9][0-9]*)(?:-|$)`)
	// workflowRefPattern reads the workflow file from GITHUB_WORKFLOW_REF, such as
	// dominic-r/tip/.github/workflows/ggml.yml@refs/heads/main. signing.d5apis.ca lets tip's identity sign only
	// products named tip-*, so ggml.yml's archives are product tip-ggml.
	workflowRefPattern = regexp.MustCompile(`^[^/]+/[^/]+/\.github/workflows/([a-z][a-z0-9-]{0,57})\.yml@`)
	// platformPattern is signing.d5apis.ca's platform label, such as linux-amd64.
	platformPattern = regexp.MustCompile(`^[a-z0-9]+-[a-z0-9_]+$`)
)

// signArtifact is one file of a SignManifest request, in Connect's JSON names.
type signArtifact struct {
	Product  string `json:"product"`
	File     string `json:"file"`
	Platform string `json:"platform"`
	SHA256   string `json:"sha256"`
}

type signManifestRequest struct {
	Release   string         `json:"release"`
	Commit    string         `json:"commit"`
	RunID     string         `json:"runId"`
	Artifacts []signArtifact `json:"artifacts"`
}

// signManifestResponse holds the signed d5.manifest-attestation.v1 envelope, which Connect's JSON writes as base64
// since it is a bytes field. The per-artifact envelopes it also returns are not published: the manifest names every
// file and sum under one signature.
type signManifestResponse struct {
	ManifestEnvelope []byte `json:"manifestEnvelope"`
}

// signedManifest is the part of the manifest envelope tip sign checks: its files and sums (base/signing's
// ManifestEntry). The identity fields are the verifier's to check.
type signedManifest struct {
	Artifacts []struct {
		File   string `json:"file"`
		SHA256 string `json:"sha256"`
	} `json:"artifacts"`
}

// platformFlag is a repeated --platform GLOB=OS-ARCH, for files whose names do not end in .<os>-<arch>.tar.gz.
type platformFlag []struct{ glob, platform string }

func (p *platformFlag) String() string { return "" }

func (p *platformFlag) Set(v string) error {
	glob, platform, ok := strings.Cut(v, "=")
	if !ok || glob == "" || !platformPattern.MatchString(platform) {
		return fmt.Errorf("--platform %q: give GLOB=OS-ARCH, such as 'T3-Code-*=darwin-arm64'", v)
	}
	if _, err := filepath.Match(glob, ""); err != nil {
		return fmt.Errorf("--platform %q: %w", v, err)
	}
	*p = append(*p, struct{ glob, platform string }{glob, platform})
	return nil
}

func runSign(args []string) int {
	fl := flag.NewFlagSet("sign", flag.ExitOnError)
	server := fl.String("server", "https://signing.d5apis.ca", "signing service base URL")
	tag := fl.String("tag", "", "the release's tag, holding its d5.YYYYMMDD.N stamp")
	out := fl.String("out", "", "where to write the signed manifest")
	var platforms platformFlag
	fl.Var(&platforms, "platform", "GLOB=OS-ARCH for files without .<os>-<arch>.tar.gz; repeatable")
	_ = fl.Parse(args)
	if fl.NArg() == 0 || *tag == "" || *out == "" {
		usage()
	}
	if err := sign(*server, *tag, platforms, *out, fl.Args(), os.Getenv); err != nil {
		fmt.Fprintln(os.Stderr, "tip sign:", err)
		return 1
	}
	return 0
}

// sign asks server to sign files as one release manifest, with this workflow run's OIDC token, and writes the signed
// manifest to out.
func sign(server, tag string, platforms platformFlag, out string, files []string, getenv func(string) string) error {
	req, err := manifestRequest(tag, platforms, files, getenv)
	if err != nil {
		return err
	}
	token, err := oidcToken(getenv)
	if err != nil {
		return err
	}
	resp, err := signManifest(server, token, req)
	if err != nil {
		return err
	}
	if err := checkManifest(req, resp.ManifestEnvelope); err != nil {
		return err
	}
	return os.WriteFile(out, resp.ManifestEnvelope, 0o644)
}

// manifestRequest sums files and names the product, release, commit and run the token must match.
func manifestRequest(tag string, platforms platformFlag, files []string, getenv func(string) string) (signManifestRequest, error) {
	w := workflowRefPattern.FindStringSubmatch(getenv("GITHUB_WORKFLOW_REF"))
	if w == nil {
		return signManifestRequest{}, fmt.Errorf("GITHUB_WORKFLOW_REF %q names no .github/workflows/<name>.yml; run tip sign in a workflow", getenv("GITHUB_WORKFLOW_REF"))
	}
	product := "tip-" + w[1]
	m := stampPattern.FindStringSubmatch(tag)
	if m == nil {
		return signManifestRequest{}, fmt.Errorf("tag %q has no -d5.YYYYMMDD.N stamp", tag)
	}
	req := signManifestRequest{
		Release: "r" + m[1] + "." + m[2],
		Commit:  getenv("GITHUB_SHA"),
		RunID:   getenv("GITHUB_RUN_ID") + "/" + getenv("GITHUB_RUN_ATTEMPT"),
	}
	if req.Commit == "" || req.RunID == "/" {
		return signManifestRequest{}, errors.New("GITHUB_SHA, GITHUB_RUN_ID and GITHUB_RUN_ATTEMPT must be set; run tip sign in a workflow")
	}
	seen := map[string]bool{}
	for _, path := range files {
		name := filepath.Base(path)
		if seen[name] {
			return signManifestRequest{}, fmt.Errorf("two files are named %s", name)
		}
		seen[name] = true
		if fi, err := os.Lstat(path); err != nil {
			return signManifestRequest{}, err
		} else if !fi.Mode().IsRegular() {
			return signManifestRequest{}, fmt.Errorf("%s is not a regular file", path)
		}
		platform, err := platformOf(name, platforms)
		if err != nil {
			return signManifestRequest{}, err
		}
		sum, err := fileSHA256(path)
		if err != nil {
			return signManifestRequest{}, err
		}
		req.Artifacts = append(req.Artifacts, signArtifact{
			Product:  product,
			File:     name,
			Platform: platform,
			SHA256:   sum,
		})
	}
	return req, nil
}

// platformOf is the first --platform whose glob matches name, else the one <os>-<arch> name holds, with x64 as amd64.
func platformOf(name string, platforms platformFlag) (string, error) {
	for _, p := range platforms {
		if ok, _ := filepath.Match(p.glob, name); ok {
			return p.platform, nil
		}
	}
	// An <os>-<arch> sits between dots or hyphens: a tip archive's .linux-amd64.tar.gz, a mathlib part's
	// .linux-amd64.<part>.tar.gz, t3code's -linux-x64.tar.gz.
	words := strings.FieldsFunc(name, func(r rune) bool { return r == '.' || r == '-' })
	found := ""
	for i := 0; i+1 < len(words); i++ {
		goos, arch := words[i], words[i+1]
		if arch == "x64" {
			arch = "amd64"
		}
		if !slices.Contains([]string{"linux", "darwin", "wasi"}, goos) || !slices.Contains([]string{"amd64", "arm64", "wasm32"}, arch) {
			continue
		}
		if found != "" && found != goos+"-"+arch {
			return "", fmt.Errorf("%s names both %s and %s-%s; pass --platform for it", name, found, goos, arch)
		}
		found = goos + "-" + arch
	}
	if found == "" {
		return "", fmt.Errorf("%s names no .<os>-<arch>.; pass --platform for it", name)
	}
	return found, nil
}

func fileSHA256(path string) (string, error) {
	f, err := os.Open(path)
	if err != nil {
		return "", err
	}
	defer f.Close()
	h := sha256.New()
	if _, err := io.Copy(h, f); err != nil {
		return "", err
	}
	return hex.EncodeToString(h.Sum(nil)), nil
}

// oidcToken asks GitHub Actions for an OIDC token for signing.d5apis.ca, which needs the job's id-token: write.
func oidcToken(getenv func(string) string) (string, error) {
	reqURL, reqToken := getenv("ACTIONS_ID_TOKEN_REQUEST_URL"), getenv("ACTIONS_ID_TOKEN_REQUEST_TOKEN")
	if reqURL == "" || reqToken == "" {
		return "", errors.New("no GitHub OIDC request environment; give the job permissions: id-token: write")
	}
	u, err := url.Parse(reqURL)
	if err != nil {
		return "", fmt.Errorf("ACTIONS_ID_TOKEN_REQUEST_URL: %w", err)
	}
	q := u.Query()
	q.Set("audience", signingAudience)
	u.RawQuery = q.Encode()
	req, err := http.NewRequest(http.MethodGet, u.String(), nil)
	if err != nil {
		return "", err
	}
	req.Header.Set("Authorization", "bearer "+reqToken)
	body, err := do(req)
	if err != nil {
		return "", fmt.Errorf("get an OIDC token: %w", err)
	}
	var tok struct {
		Value string `json:"value"`
	}
	if err := json.Unmarshal(body, &tok); err != nil || tok.Value == "" {
		return "", errors.New("get an OIDC token: the answer holds no value")
	}
	return tok.Value, nil
}

// signManifest posts req to server's SignManifest as Connect JSON.
func signManifest(server, token string, req signManifestRequest) (signManifestResponse, error) {
	payload, err := json.Marshal(req)
	if err != nil {
		return signManifestResponse{}, err
	}
	hreq, err := http.NewRequest(http.MethodPost, strings.TrimSuffix(server, "/")+signManifestPath, bytes.NewReader(payload))
	if err != nil {
		return signManifestResponse{}, err
	}
	hreq.Header.Set("Authorization", "Bearer "+token)
	hreq.Header.Set("Content-Type", "application/json")
	hreq.Header.Set("Connect-Protocol-Version", "1")
	body, err := do(hreq)
	if err != nil {
		return signManifestResponse{}, fmt.Errorf("SignManifest: %w", err)
	}
	var resp signManifestResponse
	if err := json.Unmarshal(bytes.TrimPrefix(body, []byte(xssiPrefix)), &resp); err != nil {
		return signManifestResponse{}, fmt.Errorf("SignManifest: decode the answer: %w", err)
	}
	return resp, nil
}

// do sends req, retrying a 5xx or a failed connection twice, and returns a 200's body.
func do(req *http.Request) ([]byte, error) {
	client := &http.Client{Timeout: time.Minute}
	var last error
	for attempt := range 3 {
		if attempt > 0 {
			time.Sleep(time.Duration(attempt) * 10 * time.Second)
			if req.GetBody != nil {
				b, err := req.GetBody()
				if err != nil {
					return nil, err
				}
				req.Body = b
			}
		}
		resp, err := client.Do(req)
		if err != nil {
			last = err
			continue
		}
		body, err := io.ReadAll(io.LimitReader(resp.Body, 8<<20))
		resp.Body.Close()
		if err != nil {
			last = err
			continue
		}
		if resp.StatusCode == http.StatusOK {
			return body, nil
		}
		last = fmt.Errorf("%s answered %s: %s", req.URL.Host, resp.Status, bytes.TrimSpace(bytes.TrimPrefix(body, []byte(xssiPrefix))))
		if resp.StatusCode < 500 {
			return nil, last
		}
	}
	return nil, last
}

// checkManifest checks that envelope names exactly req's files with their sums, so a release never publishes an
// attestation that disagrees with its SHA256SUMS.
func checkManifest(req signManifestRequest, envelope []byte) error {
	var m signedManifest
	if err := json.Unmarshal(envelope, &m); err != nil {
		return fmt.Errorf("SignManifest: the manifest envelope is not a manifest: %w", err)
	}
	want := map[string]string{}
	for _, a := range req.Artifacts {
		want[a.File] = a.SHA256
	}
	seen := map[string]bool{}
	for _, a := range m.Artifacts {
		sum, ok := want[a.File]
		if !ok || a.SHA256 != sum || seen[a.File] {
			return fmt.Errorf("SignManifest's manifest names %s with %s, which this release does not hold once", a.File, a.SHA256)
		}
		seen[a.File] = true
	}
	if len(seen) != len(want) {
		var missing []string
		for f := range want {
			if !seen[f] {
				missing = append(missing, f)
			}
		}
		slices.Sort(missing)
		return fmt.Errorf("SignManifest's manifest leaves out %s", strings.Join(missing, ", "))
	}
	return nil
}
