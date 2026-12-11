// Command tip holds the build-time checks for dominic-r/tip targets.
//
// Usage:
//
//	tip check [--comment C] [--glibc V] [--minos V] [--stamp FILE] DIR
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
	default:
		usage()
	}
}

func usage() {
	fmt.Fprintln(os.Stderr, "usage: tip check [--comment C] [--glibc V] [--minos V] [--stamp FILE] DIR")
	os.Exit(2)
}
