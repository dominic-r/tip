package main

import (
	"archive/tar"
	"compress/gzip"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
	"time"
)

func TestCheckLeanToolchain(t *testing.T) {
	src := t.TempDir()
	if err := os.WriteFile(filepath.Join(src, "lean-toolchain"), []byte("leanprover/lean4:v4.36.0\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	pin := filepath.Join(t.TempDir(), "version")
	for _, tc := range []struct {
		pin, wantErr string
	}{
		{"v4.36.0\n", ""},
		{"v4.37.0\n", "the project wants Lean v4.36.0 (lean-toolchain \"leanprover/lean4:v4.36.0\") but targets/lean/version pins v4.37.0"},
	} {
		if err := os.WriteFile(pin, []byte(tc.pin), 0o644); err != nil {
			t.Fatal(err)
		}
		err := checkLeanToolchain(src, pin)
		if tc.wantErr == "" && err != nil || tc.wantErr != "" && (err == nil || !strings.Contains(err.Error(), tc.wantErr)) {
			t.Errorf("checkLeanToolchain with pin %q = %v, want %q", tc.pin, err, tc.wantErr)
		}
	}
}

// readPart returns each entry of a part as "name size mode [-> link]", and the contents of regular files.
func readPart(t *testing.T, path string) ([]string, map[string]string) {
	t.Helper()
	f, err := os.Open(path)
	if err != nil {
		t.Fatal(err)
	}
	defer f.Close()
	gz, err := gzip.NewReader(f)
	if err != nil {
		t.Fatal(err)
	}
	tr := tar.NewReader(gz)
	var entries []string
	contents := map[string]string{}
	for {
		h, err := tr.Next()
		if err == io.EOF {
			return entries, contents
		}
		if err != nil {
			t.Fatal(err)
		}
		e := fmt.Sprintf("%s %d %o", h.Name, h.Size, h.Mode)
		if h.Typeflag == tar.TypeSymlink {
			e += " -> " + h.Linkname
		}
		if h.Uid != 0 || h.Gid != 0 {
			t.Errorf("%s: uid %d, gid %d, want 0", h.Name, h.Uid, h.Gid)
		}
		// The standard library cannot set a symlink's modification time.
		if h.Typeflag == tar.TypeReg && !h.ModTime.Equal(time.Unix(1700000000, 0)) {
			t.Errorf("%s: mtime %v, want the file's", h.Name, h.ModTime)
		}
		entries = append(entries, e)
		b, err := io.ReadAll(tr)
		if err != nil {
			t.Fatal(err)
		}
		contents[h.Name] = string(b)
	}
}

func TestPackParts(t *testing.T) {
	dir := t.TempDir()
	files := []struct {
		path, data string
		mode       os.FileMode
	}{
		{"a.b", "12345", 0o644},
		{"a/b", "123", 0o644},
		{"bin/run", "1234567", 0o755},
		{"z", "1", 0o644},
	}
	mtime := time.Unix(1700000000, 0)
	for _, f := range files {
		p := filepath.Join(dir, f.path)
		if err := os.MkdirAll(filepath.Dir(p), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(p, []byte(f.data), f.mode); err != nil {
			t.Fatal(err)
		}
		if err := os.Chtimes(p, mtime, mtime); err != nil {
			t.Fatal(err)
		}
	}
	if err := os.Symlink("a.b", filepath.Join(dir, "link")); err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(filepath.Join(dir, "empty", "refs"), 0o755); err != nil {
		t.Fatal(err)
	}

	// Path order is a.b (5), a/b (3), bin/run (7), empty/refs (0, the only directory without children), link (3, its
	// target's length), z (1); with a budget of 8 bytes the parts are [a.b a/b], [bin/run empty/refs], [link z].
	out := t.TempDir()
	parts, err := packParts(dir, "proj", out, 8, 1<<20)
	if err != nil {
		t.Fatal(err)
	}
	want := [][]string{
		{"proj/a.b 5 644", "proj/a/b 3 644"},
		{"proj/bin/run 7 755", "proj/empty/refs/ 0 755"},
		{"proj/link 0 777 -> a.b", "proj/z 1 644"},
	}
	if len(parts) != len(want) {
		t.Fatalf("packParts wrote %q, want %d parts", parts, len(want))
	}
	for i, p := range parts {
		if base := filepath.Base(p); base != fmt.Sprintf("%02d.tar.gz", i+1) {
			t.Errorf("part %d is %s", i, base)
		}
		got, contents := readPart(t, p)
		if !slices.Equal(got, want[i]) {
			t.Errorf("part %s holds %q, want %q", filepath.Base(p), got, want[i])
		}
		if i == 1 && contents["proj/bin/run"] != "1234567" {
			t.Errorf("proj/bin/run holds %q", contents["proj/bin/run"])
		}
	}

	if _, err := packParts(dir, "proj", t.TempDir(), 8, 40); err == nil || !strings.Contains(err.Error(), "over the 40-byte") {
		t.Errorf("packParts with a 40-byte limit = %v, want a part over the limit", err)
	}
}
