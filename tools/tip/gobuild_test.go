package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
)

// writeFiles writes name -> contents under dir.
func writeFiles(t *testing.T, dir string, files map[string]string) {
	t.Helper()
	for name, body := range files {
		p := filepath.Join(dir, name)
		if err := os.MkdirAll(filepath.Dir(p), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(p, []byte(body), 0o644); err != nil {
			t.Fatal(err)
		}
	}
}

// symlinkTree mirrors the files under real as symlinks under dir, as Bazel's sandbox stages action inputs.
func symlinkTree(t *testing.T, real, dir string) {
	t.Helper()
	err := filepath.WalkDir(real, func(path string, d os.DirEntry, err error) error {
		if err != nil || d.IsDir() {
			return err
		}
		rel, _ := filepath.Rel(real, path)
		link := filepath.Join(dir, rel)
		if err := os.MkdirAll(filepath.Dir(link), 0o755); err != nil {
			return err
		}
		return os.Symlink(path, link)
	})
	if err != nil {
		t.Fatal(err)
	}
}

// A module whose sources are symlinks, as in a sandbox, builds with its embedded file and -X stamp.
func TestGoBuild(t *testing.T) {
	version, runfiles := os.Getenv("TIP_TEST_GO_VERSION_FILE"), os.Getenv("RUNFILES_DIR")
	if version == "" || runfiles == "" {
		t.Fatal("TIP_TEST_GO_VERSION_FILE or RUNFILES_DIR is not set; run the test with bazel test //tools/tip:tip_test")
	}
	goroot := filepath.Join(runfiles, filepath.Dir(version))
	real, src := t.TempDir(), t.TempDir()
	writeFiles(t, real, map[string]string{
		"go.mod": "module example.com/hello\n\ngo 1.24\n",
		"cmd/hello/main.go": `package main

import (
	_ "embed"
	"fmt"
)

//go:embed greeting.txt
var greeting string

var version = "unset"

func main() { fmt.Print(greeting, " ", version) }
`,
		"cmd/hello/greeting.txt": "hello",
	})
	symlinkTree(t, real, src)

	out := filepath.Join(t.TempDir(), "hello")
	err := goBuild(goroot, src, runtime.GOOS, runtime.GOARCH, "-s -w -X main.version=v1", out, "./cmd/hello")
	if err != nil {
		t.Fatal(err)
	}
	got, err := exec.Command(out).Output()
	if err != nil {
		t.Fatal(err)
	}
	if string(got) != "hello v1" {
		t.Errorf("output %q, want %q", got, "hello v1")
	}
}

func TestCopyTree(t *testing.T) {
	real, src, dst := t.TempDir(), t.TempDir(), filepath.Join(t.TempDir(), "dst")
	writeFiles(t, real, map[string]string{"a/b.txt": "b", "d/e.txt": "e"})
	if err := os.Chmod(filepath.Join(real, "a/b.txt"), 0o555); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(filepath.Join(real, "a"), filepath.Join(src, "a")); err != nil {
		t.Fatal(err)
	}
	symlinkTree(t, filepath.Join(real, "d"), filepath.Join(src, "d"))

	if err := copyTree(src, dst); err != nil {
		t.Fatal(err)
	}
	var got []string
	filepath.WalkDir(dst, func(path string, d os.DirEntry, err error) error {
		rel, _ := filepath.Rel(dst, path)
		fi, _ := os.Lstat(path)
		got = append(got, rel+" "+fi.Mode().String())
		return nil
	})
	want := ". drwxr-xr-x\na drwxr-xr-x\na/b.txt -rwxr-xr-x\nd drwxr-xr-x\nd/e.txt -rw-r--r--"
	if strings.Join(got, "\n") != want {
		t.Errorf("copied tree:\n%s\nwant:\n%s", strings.Join(got, "\n"), want)
	}
}
