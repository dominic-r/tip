package main

import (
	"errors"
	"flag"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"runtime"
	"slices"
	"strings"
)

func runGoMake(args []string) int {
	fl := flag.NewFlagSet("go-make", flag.ExitOnError)
	bootstrap := fl.String("bootstrap", "", "the Go to build Go with (GOROOT_BOOTSTRAP)")
	src := fl.String("src", "", "the Go source tree")
	version := fl.String("version", "", "the VERSION file's contents; go-dev stands for go1.<N>.99-d5.dev")
	goexperiment := fl.String("goexperiment", "", "GOEXPERIMENT, the experiments the toolchain enables by default")
	goos := fl.String("goos", "", "GOOS the toolchain runs on")
	goarch := fl.String("goarch", "", "GOARCH the toolchain runs on")
	out := fl.String("out", "", "the empty directory to write the toolchain (GOROOT) to")
	fl.Parse(args)
	if fl.NArg() != 0 || *bootstrap == "" || *src == "" || *version == "" || *goos == "" || *goarch == "" || *out == "" {
		usage()
	}
	if err := goMake(*bootstrap, *src, *version, *goexperiment, *goos, *goarch, *out); err != nil {
		fmt.Fprintln(os.Stderr, "tip go-make:", err)
		return 1
	}
	return 0
}

// goMake builds the Go toolchain in src for goos/goarch into out, as src/make.bash does, with cgo off by default:
// it builds cmd/dist with the bootstrap Go and runs `dist bootstrap -a`, then cross-compiles cmd when goos/goarch is
// not the host's, and keeps only goos/goarch's binaries.
func goMake(bootstrap, src, version, goexperiment, goos, goarch, out string) error {
	bootstrap, err := filepath.Abs(bootstrap)
	if err != nil {
		return err
	}
	if out, err = filepath.Abs(out); err != nil {
		return err
	}
	if err := copyTree(src, out); err != nil {
		return err
	}
	if version == "go-dev" {
		if version, err = devVersion(out); err != nil {
			return err
		}
	}
	if err := os.WriteFile(filepath.Join(out, "VERSION"), []byte(version+"\n"), 0o644); err != nil {
		return err
	}

	work, err := os.MkdirTemp("", "tip-go-make-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(work)
	env, err := goEnv(work, out)
	if err != nil {
		return err
	}
	// No GOFLAGS: go-build's -modcacherw is for module downloads, which building Go makes none of.
	env = append(env, "GOFLAGS=")
	srcDir := filepath.Join(out, "src")
	// exec uses the last value of a variable that env and set both have.
	run := func(set []string, name string, args ...string) error {
		cmd := exec.Command(name, args...)
		cmd.Dir = srcDir
		cmd.Env = slices.Concat(env, set)
		cmd.Stdout, cmd.Stderr = os.Stdout, os.Stderr
		if err := cmd.Run(); err != nil {
			return fmt.Errorf("%s %s: %w", name, strings.Join(args, " "), err)
		}
		return nil
	}

	// make.bash's bootstrapenv: the bootstrap Go builds cmd/dist for the host, ignoring the target's settings.
	dist := filepath.Join(srcDir, "cmd", "dist", "dist")
	bootstrapEnv := []string{"GOROOT=" + bootstrap, "GO111MODULE=off", "GOOS=", "GOARCH=", "GOEXPERIMENT=", "GOWASM="}
	if err := run(bootstrapEnv, filepath.Join(bootstrap, "bin", "go"), "build", "-o", dist, "./cmd/dist"); err != nil {
		return err
	}
	// dist runs `uname -m` for the host's architecture, and the action has no PATH with a uname in it: put tip, which
	// runs on that host, on PATH as uname (see unameShim).
	shims := filepath.Join(work, "shims")
	self, err := os.Executable()
	if err != nil {
		return err
	}
	if err := os.Mkdir(shims, 0o755); err != nil {
		return err
	}
	if err := os.Symlink(self, filepath.Join(shims, "uname")); err != nil {
		return err
	}
	env = append(env, "GOROOT_BOOTSTRAP="+bootstrap, "GOEXPERIMENT="+goexperiment,
		"PATH="+filepath.Join(out, "bin")+string(os.PathListSeparator)+shims)
	if err := run(nil, dist, "bootstrap", "-a"); err != nil {
		return err
	}
	if err := os.Remove(dist); err != nil {
		return err
	}
	goBin := filepath.Join(out, "bin", "go")
	if err := run(nil, goBin, "version"); err != nil {
		return err
	}

	platform := goos + "_" + goarch
	if goos != runtime.GOOS || goarch != runtime.GOARCH {
		if err := run([]string{"GOOS=" + goos, "GOARCH=" + goarch}, goBin, "install", "cmd"); err != nil {
			return err
		}
		cross := filepath.Join(out, "bin", platform)
		entries, err := os.ReadDir(cross)
		if err != nil {
			return err
		}
		for _, e := range entries {
			if err := os.Rename(filepath.Join(cross, e.Name()), filepath.Join(out, "bin", e.Name())); err != nil {
				return err
			}
		}
	}
	return prune(out, platform)
}

// prune removes the binaries goMake's tree has for platforms other than platform (<goos>_<goarch>): the
// directories bin/<goos>_<goarch>/ and pkg/tool/<goos>_<goarch>/ that a host build or a cross build leaves.
func prune(goroot, platform string) error {
	var remove []string
	for _, dir := range []string{"bin", filepath.Join("pkg", "tool")} {
		entries, err := os.ReadDir(filepath.Join(goroot, dir))
		if err != nil {
			return err
		}
		for _, e := range entries {
			if strings.Contains(e.Name(), "_") && (dir == "bin" || e.Name() != platform) {
				remove = append(remove, filepath.Join(goroot, dir, e.Name()))
			}
		}
	}
	for _, p := range remove {
		if err := os.RemoveAll(p); err != nil {
			return err
		}
	}
	return nil
}

var goVersionConst = regexp.MustCompile(`(?m)^const Version = ([0-9]+)$`)

// devVersion returns the version of a local build of the Go tree at goroot: the next release's minor version with a
// patch release no real one has, as CI's stamp makes (the compiler rejects a -lang newer than its own version).
func devVersion(goroot string) (string, error) {
	data, err := os.ReadFile(filepath.Join(goroot, "src", "internal", "goversion", "goversion.go"))
	if err != nil {
		return "", err
	}
	m := goVersionConst.FindSubmatch(data)
	if m == nil {
		return "", errors.New("src/internal/goversion/goversion.go has no `const Version = N`")
	}
	return fmt.Sprintf("go1.%s.99-d5.dev", m[1]), nil
}

// unameShim is tip run as uname by go-make's dist: whatever the flags, it prints the GOARCH tip runs on, which dist's
// host detection reads from `uname -m` (and, on a Mac, `uname -a` or `uname -v`, looking for RELEASE_ARM64).
func unameShim() {
	fmt.Println(runtime.GOARCH)
}
