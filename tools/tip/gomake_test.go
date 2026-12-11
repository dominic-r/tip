package main

import (
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
)

// After a cross build, bin/ and pkg/tool/ keep only the target platform's binaries, as the release archives do.
func TestPrune(t *testing.T) {
	goroot := t.TempDir()
	writeFiles(t, goroot, map[string]string{
		"bin/go":                        "",
		"bin/gofmt":                     "",
		"bin/linux_amd64/go":            "",
		"pkg/include/textflag.h":        "",
		"pkg/tool/darwin_arm64/compile": "",
		"pkg/tool/linux_amd64/compile":  "",
		"src/cmd/go/main.go":            "",
	})
	if err := prune(goroot, "darwin_arm64"); err != nil {
		t.Fatal(err)
	}
	var got []string
	filepath.WalkDir(goroot, func(path string, d os.DirEntry, err error) error {
		if err == nil && !d.IsDir() {
			rel, _ := filepath.Rel(goroot, path)
			got = append(got, rel)
		}
		return nil
	})
	slices.Sort(got)
	want := "bin/go bin/gofmt pkg/include/textflag.h pkg/tool/darwin_arm64/compile src/cmd/go/main.go"
	if strings.Join(got, " ") != want {
		t.Errorf("left %v, want %s", got, want)
	}
}

func TestDevVersion(t *testing.T) {
	goroot := t.TempDir()
	writeFiles(t, goroot, map[string]string{
		"src/internal/goversion/goversion.go": "package goversion\n\n// Version is ...\nconst Version = 28\n",
	})
	got, err := devVersion(goroot)
	if err != nil || got != "go1.28.99-d5.dev" {
		t.Errorf("devVersion = %q, %v; want go1.28.99-d5.dev", got, err)
	}
}
