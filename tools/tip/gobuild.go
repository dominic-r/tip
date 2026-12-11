package main

import (
	"flag"
	"fmt"
	"io"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
)

func runGoBuild(args []string) int {
	fl := flag.NewFlagSet("go-build", flag.ExitOnError)
	goroot := fl.String("goroot", "", "the Go SDK to build with")
	src := fl.String("src", "", "the module's root directory")
	goos := fl.String("goos", "", "GOOS to build for")
	goarch := fl.String("goarch", "", "GOARCH to build for")
	ldflags := fl.String("ldflags", "", "go build -ldflags")
	out := fl.String("out", "", "the executable to write")
	fl.Parse(args)
	if fl.NArg() != 1 || *goroot == "" || *src == "" || *goos == "" || *goarch == "" || *out == "" {
		usage()
	}
	if err := goBuild(*goroot, *src, *goos, *goarch, *ldflags, *out, fl.Arg(0)); err != nil {
		fmt.Fprintln(os.Stderr, "tip go-build:", err)
		return 1
	}
	return 0
}

// goBuild runs `go build -trimpath` of pkg in a copy of the module at src, for goos/goarch with cgo off.
func goBuild(goroot, src, goos, goarch, ldflags, out, pkg string) error {
	goroot, err := filepath.Abs(goroot)
	if err != nil {
		return err
	}
	if out, err = filepath.Abs(out); err != nil {
		return err
	}
	work, err := os.MkdirTemp("", "tip-go-build-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(work)

	// A copy, not the input tree: Bazel stages inputs as symlinks, and //go:embed rejects symlinked files.
	dir := filepath.Join(work, "src")
	if err := copyTree(src, dir); err != nil {
		return err
	}
	env, err := goEnv(work, goroot)
	if err != nil {
		return err
	}
	cmd := exec.Command(filepath.Join(goroot, "bin", "go"), "build", "-trimpath", "-ldflags="+ldflags, "-o", out, pkg)
	cmd.Dir = dir
	cmd.Env = append(env, "GOOS="+goos, "GOARCH="+goarch)
	cmd.Stdout, cmd.Stderr = os.Stdout, os.Stderr
	return cmd.Run()
}

// goEnv returns the whole environment for a go command with the Go at goroot: absolute caches and a home under work,
// which Bazel's action environment lacks, no go.env file and no toolchain switch, and cgo off.
func goEnv(work, goroot string) ([]string, error) {
	env := []string{
		"GOROOT=" + goroot,
		"GOTOOLCHAIN=local",
		"GOENV=off",
		// The module cache is read-only otherwise, and work could not be removed.
		"GOFLAGS=-modcacherw",
		"CGO_ENABLED=0",
	}
	for _, d := range []string{"HOME", "GOCACHE", "GOMODCACHE", "GOPATH", "TMPDIR"} {
		p := filepath.Join(work, d)
		if err := os.Mkdir(p, 0o755); err != nil {
			return nil, err
		}
		env = append(env, d+"="+p)
	}
	return env, nil
}

// copyTree copies the files under src to dst, following symlinks, so dst holds only regular files and directories.
// Files keep their executable bits and become writable.
func copyTree(src, dst string) error {
	return filepath.WalkDir(src, func(path string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		rel, err := filepath.Rel(src, path)
		if err != nil {
			return err
		}
		target := filepath.Join(dst, rel)
		fi, err := os.Stat(path)
		if err != nil {
			return err
		}
		if fi.IsDir() {
			if err := os.MkdirAll(target, 0o755); err != nil {
				return err
			}
			if d.Type()&fs.ModeSymlink != 0 && path != src {
				// WalkDir does not descend into a symlink to a directory.
				return copyTree(path+string(filepath.Separator), target)
			}
			return nil
		}
		return copyFile(path, target, fi.Mode().Perm()|0o200)
	})
}

func copyFile(src, dst string, perm fs.FileMode) error {
	in, err := os.Open(src)
	if err != nil {
		return err
	}
	defer in.Close()
	out, err := os.OpenFile(dst, os.O_CREATE|os.O_EXCL|os.O_WRONLY, perm)
	if err != nil {
		return err
	}
	if _, err := io.Copy(out, in); err != nil {
		out.Close()
		return err
	}
	return out.Close()
}
