package main

import (
	"archive/tar"
	"compress/gzip"
	"context"
	"errors"
	"flag"
	"fmt"
	"io"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"slices"
	"strings"
	"sync"
	"time"
)

const (
	// A part holds files up to this many bytes before compression, so it compresses to well under partLimit.
	partBudget = 4 << 30
	// GitHub rejects release assets of 2 GiB or more.
	partLimit = 2_000_000_000
)

func runLakeBuild(args []string) int {
	fl := flag.NewFlagSet("lake-build", flag.ExitOnError)
	lake := fl.String("lake", "", "the lake executable, in the bin/ of the Lean release to build with")
	src := fl.String("src", "", "the Lake project's root directory, which holds lean-toolchain")
	leanVersion := fl.String("lean-version", "", "the file naming the Lean release tag the project must want, such as v4.36.0")
	target := fl.String("target", "", "the lake target to build, such as Mathlib")
	name := fl.String("name", "", "the directory the project sits under in each part")
	timeout := fl.Duration("timeout", 0, "stop lake build after this long (0: no limit)")
	out := fl.String("out", "", "the directory to write the parts, 01.tar.gz, 02.tar.gz and so on, to")
	fl.Parse(args)
	if fl.NArg() != 0 || *lake == "" || *src == "" || *leanVersion == "" || *target == "" || *name == "" || *out == "" {
		usage()
	}
	if err := lakeBuild(*lake, *src, *leanVersion, *target, *name, *timeout, *out); err != nil {
		fmt.Fprintln(os.Stderr, "tip lake-build:", err)
		return 1
	}
	return 0
}

// lakeBuild builds target in a writable copy of the Lake project at src with the Lean release lake belongs to, and
// packs the built project into parts under out.
func lakeBuild(lake, src, leanVersionFile, target, name string, timeout time.Duration, out string) error {
	if err := checkLeanToolchain(src, leanVersionFile); err != nil {
		return err
	}
	lake, err := filepath.Abs(lake)
	if err != nil {
		return err
	}
	work, err := os.MkdirTemp("", "tip-lake-build-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(work)
	dir := filepath.Join(work, name)
	if err := copyTree(src, dir); err != nil {
		return err
	}

	// The action's environment with Lean first on PATH, and a home and temporary directory of its own. Lake fetches
	// the project's dependencies with git (and release archives with curl and tar), found on the rest of PATH.
	env := os.Environ()
	for _, d := range []string{"home", "tmp"} {
		if err := os.Mkdir(filepath.Join(work, d), 0o755); err != nil {
			return err
		}
	}
	env = append(env,
		"PATH="+filepath.Dir(lake)+string(filepath.ListSeparator)+os.Getenv("PATH"),
		"HOME="+filepath.Join(work, "home"),
		"TMPDIR="+filepath.Join(work, "tmp"),
	)
	ctx := context.Background()
	if timeout > 0 {
		var cancel context.CancelFunc
		ctx, cancel = context.WithTimeout(ctx, timeout)
		defer cancel()
	}
	run := func(args ...string) error {
		cmd := exec.CommandContext(ctx, lake, args...)
		cmd.Dir = dir
		cmd.Env = env
		cmd.Stdout, cmd.Stderr = os.Stdout, os.Stderr
		if err := cmd.Run(); err != nil {
			if ctx.Err() != nil {
				return fmt.Errorf("lake %s: stopped after %v", strings.Join(args, " "), timeout)
			}
			return fmt.Errorf("lake %s: %w", strings.Join(args, " "), err)
		}
		return nil
	}
	if err := run("build", target); err != nil {
		return err
	}
	// Fails when anything target needs is still unbuilt.
	if err := run("build", "--no-build", target); err != nil {
		return err
	}
	oleans := 0
	filepath.WalkDir(filepath.Join(dir, ".lake", "build", "lib", "lean", target), func(_ string, d fs.DirEntry, err error) error {
		if err == nil && strings.HasSuffix(d.Name(), ".olean") {
			oleans++
		}
		return nil
	})
	fmt.Printf("%d %s oleans\n", oleans, target)

	parts, err := packParts(dir, name, out, partBudget, partLimit)
	if err != nil {
		return err
	}
	for _, p := range parts {
		fi, err := os.Stat(p)
		if err != nil {
			return err
		}
		fmt.Printf("%s %d\n", filepath.Base(p), fi.Size())
	}
	return nil
}

// checkLeanToolchain fails unless the project's lean-toolchain, such as leanprover/lean4:v4.36.0, names the tag in
// leanVersionFile.
func checkLeanToolchain(src, leanVersionFile string) error {
	toolchain, err := os.ReadFile(filepath.Join(src, "lean-toolchain"))
	if err != nil {
		return err
	}
	pin, err := os.ReadFile(leanVersionFile)
	if err != nil {
		return err
	}
	text := strings.TrimSpace(string(toolchain))
	want := text[strings.LastIndex(text, ":")+1:]
	if have := strings.TrimSpace(string(pin)); want != have {
		return fmt.Errorf("the project wants Lean %s (lean-toolchain %q) but targets/lean/version pins %s: bump both together",
			want, text, have)
	}
	return nil
}

// packParts writes the files, symlinks and empty directories under dir, sorted by path, to out as 01.tar.gz,
// 02.tar.gz and so on, each under name/: a part takes files until the next would bring it past budget bytes before
// compression. It fails when a compressed part reaches limit bytes. Other directories are not entries: extracting a
// part creates its files' parents. Empty ones are, because git needs a clone's empty .git/refs/ to see a repository,
// and Lake runs git in each dependency's clone.
func packParts(dir, name, out string, budget, limit int64) ([]string, error) {
	type entry struct {
		rel  string
		size int64
	}
	var entries []entry
	err := filepath.WalkDir(dir, func(path string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if d.IsDir() {
			if path == dir {
				return nil
			}
			if children, err := os.ReadDir(path); err != nil || len(children) > 0 {
				return err
			}
		}
		fi, err := d.Info()
		if err != nil {
			return err
		}
		rel, err := filepath.Rel(dir, path)
		if err != nil {
			return err
		}
		// A symlink counts the length of its target, as find -printf %s does; a directory holds no data.
		size := fi.Size()
		if fi.IsDir() {
			size = 0
		}
		entries = append(entries, entry{filepath.ToSlash(rel), size})
		return nil
	})
	if err != nil {
		return nil, err
	}
	if len(entries) == 0 {
		return nil, fmt.Errorf("%s has no files", dir)
	}
	// Byte order of the whole path, not WalkDir's per-directory order, as `LC_ALL=C sort` did.
	slices.SortFunc(entries, func(a, b entry) int { return strings.Compare(a.rel, b.rel) })

	var groups [][]string
	var total int64
	for i, e := range entries {
		if i == 0 || total > 0 && total+e.size > budget {
			groups = append(groups, nil)
			total = 0
		}
		groups[len(groups)-1] = append(groups[len(groups)-1], e.rel)
		total += e.size
	}

	parts := make([]string, len(groups))
	errs := make([]error, len(groups))
	var wg sync.WaitGroup
	for i, g := range groups {
		parts[i] = filepath.Join(out, fmt.Sprintf("%02d.tar.gz", i+1))
		wg.Go(func() { errs[i] = writePart(parts[i], dir, name, g, limit) })
	}
	wg.Wait()
	return parts, errors.Join(errs...)
}

// writePart writes the files rels under dir to part as a gzip-compressed tar, each named name/<rel>.
func writePart(part, dir, name string, rels []string, limit int64) error {
	f, err := os.Create(part)
	if err != nil {
		return err
	}
	defer f.Close()
	gz, err := gzip.NewWriterLevel(f, 6)
	if err != nil {
		return err
	}
	tw := tar.NewWriter(gz)
	for _, rel := range rels {
		if err := addTarEntry(tw, filepath.Join(dir, filepath.FromSlash(rel)), name+"/"+rel); err != nil {
			return fmt.Errorf("%s: %w", part, err)
		}
	}
	if err := tw.Close(); err != nil {
		return err
	}
	if err := gz.Close(); err != nil {
		return err
	}
	if err := f.Close(); err != nil {
		return err
	}
	fi, err := os.Stat(part)
	if err != nil {
		return err
	}
	if fi.Size() >= limit {
		return fmt.Errorf("%s is %d bytes, over the %d-byte release asset limit: lower partBudget", part, fi.Size(), limit)
	}
	return nil
}

// addTarEntry writes the file, symlink or directory at path as name, keeping its mode and modification time; the owner is 0.
func addTarEntry(tw *tar.Writer, path, name string) error {
	fi, err := os.Lstat(path)
	if err != nil {
		return err
	}
	link := ""
	if fi.Mode()&fs.ModeSymlink != 0 {
		if link, err = os.Readlink(path); err != nil {
			return err
		}
	}
	h, err := tar.FileInfoHeader(fi, link)
	if err != nil {
		return err
	}
	h.Name = name
	if fi.IsDir() {
		h.Name += "/"
	}
	h.Uid, h.Gid, h.Uname, h.Gname = 0, 0, "", ""
	if err := tw.WriteHeader(h); err != nil {
		return err
	}
	if !fi.Mode().IsRegular() {
		return nil
	}
	r, err := os.Open(path)
	if err != nil {
		return err
	}
	defer r.Close()
	_, err = io.Copy(tw, r)
	return err
}
