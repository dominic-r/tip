// Command tip holds the build-time checks and version resolution for dominic-r/tip targets.
//
// Usage:
//
//	tip check [--comment C] [--glibc V] [--minos V] [--stamp FILE] DIR
//	tip go-build --goroot DIR --src DIR --goos OS --goarch ARCH [--ldflags FLAGS] --out FILE PACKAGE
//	tip smoke ARCHIVE SPEC_FILE
//	tip resolve sqlite|mpfr
package main

import (
	"fmt"
	"os"
)

func main() {
	if len(os.Args) < 2 {
		usage()
	}
	switch os.Args[1] {
	case "check":
		os.Exit(runCheck(os.Args[2:]))
	case "go-build":
		os.Exit(runGoBuild(os.Args[2:]))
	case "smoke":
		os.Exit(runSmoke(os.Args[2:]))
	case "resolve":
		os.Exit(runResolve(os.Args[2:]))
	default:
		usage()
	}
}

func usage() {
	fmt.Fprintln(os.Stderr, `usage:
  tip check [--comment C] [--glibc V] [--minos V] [--stamp FILE] DIR
  tip go-build --goroot DIR --src DIR --goos OS --goarch ARCH [--ldflags FLAGS] --out FILE PACKAGE
  tip smoke ARCHIVE SPEC_FILE
  tip resolve sqlite|mpfr`)
	os.Exit(2)
}
