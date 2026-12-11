package main

import (
	"bytes"
	"debug/elf"
	"debug/macho"
	"encoding/binary"
	"errors"
	"flag"
	"fmt"
	"io"
	"io/fs"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strconv"
	"strings"
)

// rules holds what tip check enforces. An empty field skips its rule.
type rules struct {
	comment string // the compiler line every ELF file and archive must carry in .comment, and the only one allowed
	glibc   string // the newest GLIBC_ version an ELF executable or shared library may need
	minos   string // the minos every Mach-O file and archive member must have
}

// Shared libraries a Linux file may need without shipping them: glibc's own.
var glibcLibs = []string{
	"libc.so.6", "libm.so.6", "libpthread.so.0", "libdl.so.2", "librt.so.1",
	"ld-linux-x86-64.so.2", "ld-linux-aarch64.so.1",
}

var glibcVersion = regexp.MustCompile(`^GLIBC_([0-9]+(\.[0-9]+)+)$`)

const lcBuildVersion = 0x32

func runCheck(args []string) int {
	var r rules
	fl := flag.NewFlagSet("check", flag.ExitOnError)
	fl.StringVar(&r.comment, "comment", "", "the only compiler line allowed in ELF .comment sections (empty: skip)")
	fl.StringVar(&r.glibc, "glibc", "", "the newest glibc version ELF executables and shared libraries may need (empty: skip)")
	fl.StringVar(&r.minos, "minos", "", "the macOS minimum every Mach-O file must have (empty: skip)")
	stamp := fl.String("stamp", "", "a file to create when every check passes, for Bazel validation actions")
	fl.Parse(args)
	if fl.NArg() == 0 {
		usage()
	}
	var problems []string
	for _, dir := range fl.Args() {
		p, err := check(dir, r)
		if err != nil {
			fmt.Fprintln(os.Stderr, "tip check:", err)
			return 1
		}
		problems = append(problems, p...)
	}
	for _, p := range problems {
		fmt.Fprintln(os.Stderr, "tip check: "+p)
	}
	if len(problems) > 0 {
		return 1
	}
	if *stamp != "" {
		if err := os.WriteFile(*stamp, nil, 0o644); err != nil {
			fmt.Fprintln(os.Stderr, "tip check:", err)
			return 1
		}
	}
	return 0
}

type checker struct {
	rules
	shipped  map[string]bool // base names of every file and symlink under the checked directory
	problems []string
}

func (c *checker) fail(name, format string, args ...any) {
	c.problems = append(c.problems, name+": "+fmt.Sprintf(format, args...))
}

// check returns one line per rule that a file under dir breaks.
func check(dir string, r rules) ([]string, error) {
	c := &checker{rules: r, shipped: map[string]bool{}}
	var files []string
	err := walk(dir, func(path string, d fs.DirEntry) {
		c.shipped[d.Name()] = true
		// Follow symlinks: Bazel stages action inputs as symlinks to the real files.
		if fi, err := os.Stat(path); err == nil && fi.Mode().IsRegular() {
			files = append(files, path)
		}
	})
	if err != nil {
		return nil, err
	}

	found := false
	for _, path := range files {
		name, _ := filepath.Rel(dir, path)
		ok, err := c.checkFile(path, name)
		if err != nil {
			c.fail(name, "%v", err)
		}
		found = found || ok
	}
	if !found {
		c.fail(dir, "no ELF, Mach-O, ar or WebAssembly file to check")
	}
	return c.problems, nil
}

// walk calls fn for each file and symlink under dir that is not a directory, descending into symlinks to directories:
// tip_archive stages a directory output, such as a cmake() install's lib/, as one symlink to it.
func walk(dir string, fn func(path string, d fs.DirEntry)) error {
	return filepath.WalkDir(dir, func(path string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() {
			return err
		}
		if d.Type()&fs.ModeSymlink != 0 {
			if fi, err := os.Stat(path); err == nil && fi.IsDir() {
				// WalkDir does not descend into a symlink root; with a trailing separator the root resolves to the
				// directory, and the paths under it keep the link's name.
				return walk(path+string(filepath.Separator), fn)
			}
		}
		fn(path, d)
		return nil
	})
}

// checkFile checks one file and reports whether it was an ELF, Mach-O, ar or WebAssembly file.
func (c *checker) checkFile(path, name string) (bool, error) {
	f, err := os.Open(path)
	if err != nil {
		return false, err
	}
	defer f.Close()
	fi, err := f.Stat()
	if err != nil {
		return false, err
	}

	switch magic(f) {
	case "elf":
		ef, err := elf.NewFile(f)
		if err != nil {
			return true, err
		}
		comments, err := elfComments(ef)
		if err != nil {
			return true, err
		}
		c.checkComments(name, comments)
		return true, c.checkLinking(name, ef)
	case "macho":
		if parts, ok := fatArchives(f); ok {
			var members []*io.SectionReader
			for _, s := range parts {
				m, err := arMembers(s, s.Size())
				if err != nil {
					return true, err
				}
				members = append(members, m...)
			}
			return true, c.checkMembers(name, members)
		}
		minos, err := machoMinos(f)
		if err != nil {
			return true, err
		}
		c.checkMinos(name, minos)
		return true, nil
	case "ar":
		return true, c.checkArchive(name, f, fi.Size())
	case "wasm":
		// No rule applies to WebAssembly: it has no .comment section, glibc or minos.
		return true, nil
	}
	return false, nil
}

func magic(r io.ReaderAt) string {
	b := make([]byte, 8)
	if _, err := r.ReadAt(b, 0); err != nil {
		return ""
	}
	switch {
	case bytes.HasPrefix(b, []byte("\x7fELF")):
		return "elf"
	case bytes.HasPrefix(b, []byte{0xcf, 0xfa, 0xed, 0xfe}),
		bytes.HasPrefix(b, []byte{0xce, 0xfa, 0xed, 0xfe}),
		bytes.HasPrefix(b, []byte{0xca, 0xfe, 0xba, 0xbe}):
		return "macho"
	case string(b) == "!<arch>\n":
		return "ar"
	case bytes.HasPrefix(b, []byte("\x00asm")):
		return "wasm"
	}
	return ""
}

// checkArchive checks an ar archive as one unit: as Mach-O when any member is Mach-O, as ELF otherwise.
func (c *checker) checkArchive(name string, r io.ReaderAt, size int64) error {
	members, err := arMembers(r, size)
	if err != nil {
		return err
	}
	return c.checkMembers(name, members)
}

// checkMembers checks the members of one or more ar archives as one unit, as checkArchive does.
func (c *checker) checkMembers(name string, members []*io.SectionReader) error {
	var comments, minos []string
	isMacho := false
	for _, m := range members {
		switch magic(m) {
		case "elf":
			ef, err := elf.NewFile(m)
			if err != nil {
				return err
			}
			mc, err := elfComments(ef)
			if err != nil {
				return err
			}
			comments = append(comments, mc...)
		case "macho":
			isMacho = true
			mm, err := machoMinos(m)
			if err != nil {
				return err
			}
			minos = append(minos, mm...)
		}
	}
	if isMacho {
		c.checkMinos(name, minos)
	} else {
		c.checkComments(name, comments)
	}
	return nil
}

// fatArchives returns the slices of a universal file whose slices are all ar archives, such as a universal static
// library from lipo, which debug/macho cannot read; ok is false for any other file.
func fatArchives(r io.ReaderAt) (parts []*io.SectionReader, ok bool) {
	hdr := make([]byte, 8)
	if _, err := r.ReadAt(hdr, 0); err != nil || binary.BigEndian.Uint32(hdr) != macho.MagicFat {
		return nil, false
	}
	n := binary.BigEndian.Uint32(hdr[4:])
	arch := make([]byte, 20) // struct fat_arch: cputype, cpusubtype, offset, size, align
	for i := range n {
		if _, err := r.ReadAt(arch, 8+int64(i)*20); err != nil {
			return nil, false
		}
		s := io.NewSectionReader(r, int64(binary.BigEndian.Uint32(arch[8:])), int64(binary.BigEndian.Uint32(arch[12:])))
		if magic(s) != "ar" {
			return nil, false
		}
		parts = append(parts, s)
	}
	return parts, n > 0
}

// arMembers returns the members of a System V/GNU or BSD ar archive, symbol and name tables included.
func arMembers(r io.ReaderAt, size int64) ([]*io.SectionReader, error) {
	var members []*io.SectionReader
	hdr := make([]byte, 60)
	for off := int64(8); off < size; {
		if _, err := r.ReadAt(hdr, off); err != nil {
			return nil, fmt.Errorf("ar member header at %d: %w", off, err)
		}
		if string(hdr[58:]) != "`\n" {
			return nil, fmt.Errorf("ar member header at %d: bad terminator", off)
		}
		n, err := strconv.ParseInt(strings.TrimSpace(string(hdr[48:58])), 10, 64)
		if err != nil || n < 0 {
			return nil, fmt.Errorf("ar member header at %d: bad size %q", off, hdr[48:58])
		}
		start, length := off+60, n
		// A BSD member named "#1/<len>" stores its name in the first <len> bytes of its data.
		if name := strings.TrimSpace(string(hdr[:16])); strings.HasPrefix(name, "#1/") {
			nl, err := strconv.ParseInt(name[3:], 10, 64)
			if err != nil || nl > n {
				return nil, fmt.Errorf("ar member header at %d: bad BSD name %q", off, name)
			}
			start, length = start+nl, length-nl
		}
		members = append(members, io.NewSectionReader(r, start, length))
		off += 60 + n + n%2
	}
	return members, nil
}

func elfComments(f *elf.File) ([]string, error) {
	s := f.Section(".comment")
	if s == nil {
		return nil, nil
	}
	data, err := s.Data()
	if err != nil {
		return nil, err
	}
	var out []string
	for _, line := range strings.Split(string(data), "\x00") {
		if line = strings.TrimRight(line, " "); line != "" {
			out = append(out, line)
		}
	}
	return out, nil
}

func (c *checker) checkComments(name string, comments []string) {
	if c.comment == "" {
		return
	}
	slices.Sort(comments)
	seen := false
	for _, line := range slices.Compact(comments) {
		switch {
		case line == c.comment:
			seen = true
		case strings.HasPrefix(line, "Linker: LLD "):
		default:
			c.fail(name, "built by '%s', not '%s'", line, c.comment)
		}
	}
	if !seen {
		c.fail(name, "no object carries '%s'", c.comment)
	}
}

// checkLinking checks the glibc versions and shared libraries an ELF executable or shared library needs.
func (c *checker) checkLinking(name string, f *elf.File) error {
	if f.Type != elf.ET_EXEC && f.Type != elf.ET_DYN {
		return nil
	}
	if c.glibc != "" && f.SectionByType(elf.SHT_GNU_VERNEED) != nil {
		needs, err := f.DynamicVersionNeeds()
		if err != nil {
			return err
		}
		var versions []string
		for _, n := range needs {
			for _, d := range n.Needs {
				if m := glibcVersion.FindStringSubmatch(d.Dep); m != nil {
					versions = append(versions, m[1])
				}
			}
		}
		slices.SortFunc(versions, compareVersions)
		for _, v := range slices.Compact(versions) {
			if compareVersions(v, c.glibc) > 0 {
				c.fail(name, "needs GLIBC_%s, newer than %s", v, c.glibc)
			}
		}
	}
	libs, err := f.ImportedLibraries()
	if err != nil {
		return err
	}
	for _, lib := range libs {
		if !slices.Contains(glibcLibs, lib) && !c.shipped[lib] {
			c.fail(name, "needs %s, which is neither glibc's nor shipped", lib)
		}
	}
	return nil
}

// compareVersions compares dotted numeric versions such as 2.41 and 2.2.5.
func compareVersions(a, b string) int {
	as, bs := strings.Split(a, "."), strings.Split(b, ".")
	for i := range max(len(as), len(bs)) {
		var x, y int
		if i < len(as) {
			x, _ = strconv.Atoi(as[i])
		}
		if i < len(bs) {
			y, _ = strconv.Atoi(bs[i])
		}
		if x != y {
			return x - y
		}
	}
	return 0
}

// machoMinos returns the minos of each LC_BUILD_VERSION in a thin or universal Mach-O file, formatted as otool does.
func machoMinos(r io.ReaderAt) ([]string, error) {
	var files []*macho.File
	if ff, err := macho.NewFatFile(r); err == nil {
		for _, a := range ff.Arches {
			files = append(files, a.File)
		}
	} else if !errors.Is(err, macho.ErrNotFat) {
		return nil, err
	} else {
		f, err := macho.NewFile(r)
		if err != nil {
			return nil, err
		}
		files = append(files, f)
	}

	var out []string
	for _, f := range files {
		for _, l := range f.Loads {
			raw := l.Raw()
			if len(raw) < 16 || f.ByteOrder.Uint32(raw) != lcBuildVersion {
				continue
			}
			v := f.ByteOrder.Uint32(raw[12:])
			s := fmt.Sprintf("%d.%d", v>>16, v>>8&0xff)
			if v&0xff != 0 {
				s += fmt.Sprintf(".%d", v&0xff)
			}
			out = append(out, s)
		}
	}
	return out, nil
}

func (c *checker) checkMinos(name string, minos []string) {
	if c.minos == "" {
		return
	}
	if len(minos) == 0 {
		c.fail(name, "has no LC_BUILD_VERSION")
		return
	}
	slices.Sort(minos)
	for _, v := range slices.Compact(minos) {
		if v != c.minos {
			c.fail(name, "minos %s, not %s", v, c.minos)
		}
	}
}
