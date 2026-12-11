// Command tip holds the build-time checks, Go and Lake builds, version resolution and release signing for
// dominic-r/tip targets.
//
// Usage:
//
//	tip check [--comment C] [--glibc V] [--minos V] [--stamp FILE] DIR...
//	tip go-build --goroot DIR --src DIR --goos OS --goarch ARCH [--ldflags FLAGS] --out FILE PACKAGE
//	tip go-make --bootstrap DIR --src DIR --version V [--goexperiment E] --goos OS --goarch ARCH --out DIR
//	tip lake-build --lake FILE --src DIR --lean-version FILE --target T --name N [--timeout D] --out DIR
//	tip smoke ARCHIVE SPEC_FILE
//	tip resolve sqlite|mpfr|lean
//	tip sign --product P --tag TAG --out FILE [--server URL] [--platform GLOB=OS-ARCH]... FILE...
package main

import (
	"fmt"
	"os"
	"path/filepath"
)

func main() {
	if filepath.Base(os.Args[0]) == "uname" {
		unameShim()
		return
	}
	if len(os.Args) < 2 {
		usage()
	}
	switch os.Args[1] {
	case "check":
		os.Exit(runCheck(os.Args[2:]))
	case "go-build":
		os.Exit(runGoBuild(os.Args[2:]))
	case "go-make":
		os.Exit(runGoMake(os.Args[2:]))
	case "lake-build":
		os.Exit(runLakeBuild(os.Args[2:]))
	case "smoke":
		os.Exit(runSmoke(os.Args[2:]))
	case "resolve":
		os.Exit(runResolve(os.Args[2:]))
	case "sign":
		os.Exit(runSign(os.Args[2:]))
	default:
		usage()
	}
}

func usage() {
	fmt.Fprintln(os.Stderr, `usage:
  tip check [--comment C] [--glibc V] [--minos V] [--stamp FILE] DIR...
  tip go-build --goroot DIR --src DIR --goos OS --goarch ARCH [--ldflags FLAGS] --out FILE PACKAGE
  tip go-make --bootstrap DIR --src DIR --version V [--goexperiment E] --goos OS --goarch ARCH --out DIR
  tip lake-build --lake FILE --src DIR --lean-version FILE --target T --name N [--timeout D] --out DIR
  tip smoke ARCHIVE SPEC_FILE
  tip resolve sqlite|mpfr|lean
  tip sign --product P --tag TAG --out FILE [--server URL] [--platform GLOB=OS-ARCH]... FILE...`)
	os.Exit(2)
}
