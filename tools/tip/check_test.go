package main

import (
	"os"
	"path/filepath"
	"slices"
	"testing"
)

const zigClang = "clang version 20.1.2 (https://github.com/ziglang/zig-bootstrap 7ef74e656cf8ddbd6bf891a8475892aa1afa6891)"

func TestCheck(t *testing.T) {
	linux := rules{comment: zigClang, glibc: "2.41"}
	empty := t.TempDir()
	// tip_archive stages a directory output as a symlink to it.
	linked := t.TempDir()
	target, err := filepath.Abs("testdata/glibc_2.42")
	if err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(target, filepath.Join(linked, "lib")); err != nil {
		t.Fatal(err)
	}
	for _, tc := range []struct {
		name string
		dir  string
		r    rules
		want []string
	}{
		{"zig executable", "testdata/zig_exe", linux, nil},
		{"gcc object", "testdata/gcc_object", linux, []string{
			"main.o: built by 'GCC: (GNU) 16.2.0', not '" + zigClang + "'",
			"main.o: no object carries '" + zigClang + "'",
		}},
		{"glibc too new", "testdata/glibc_2.42", linux, []string{
			"gettid: needs GLIBC_2.42, newer than 2.41",
		}},
		{"glibc rule skipped", "testdata/glibc_2.42", rules{comment: zigClang}, nil},
		{"macos minos too old", "testdata/macos_12.0", rules{minos: "13.0"}, []string{
			"main.o: minos 12.0, not 13.0",
		}},
		{"macos minos matches", "testdata/macos_12.0", rules{minos: "12.0"}, nil},
		{"zig archive", "testdata/zig_archive", linux, nil},
		{"symlinked directory", linked, linux, []string{
			"lib/gettid: needs GLIBC_2.42, newer than 2.41",
		}},
		{"empty directory", empty, linux, []string{
			empty + ": no ELF, Mach-O or ar file to check",
		}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			got, err := check(tc.dir, tc.r)
			if err != nil {
				t.Fatal(err)
			}
			if !slices.Equal(got, tc.want) {
				t.Errorf("check(%q) = %q, want %q", tc.dir, got, tc.want)
			}
		})
	}
}
