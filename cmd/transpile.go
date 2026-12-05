package cmd

import (
	"fmt"
	"go/format"
	"io"
	"os"
	"path/filepath"
	"strings"

	"github.com/n-at-han-k/gob/transpiler"
	"github.com/spf13/cobra"
)

// Transpile is `gob transpile`: Ruby in, Go out.
func Transpile() *cobra.Command {
	var out string

	cmd := &cobra.Command{
		Use:   "transpile <file.gob>...",
		Short: "Transpile Ruby to Go",
		Long: "Transpile Ruby to Go.\n\n" +
			"Reads each file and writes the Go it transpiles to. With no -o " +
			"the Go goes to stdout; with -o each input is written into that " +
			"directory under its own name with a .go extension. A single \"-\" " +
			"reads stdin.\n\n" +
			"Passing several files to one invocation is much faster than one " +
			"invocation each: the interpreter and the transpiler load once, " +
			"and each directory's constants are parsed once.",
		Args: cobra.MinimumNArgs(1),
		RunE: func(c *cobra.Command, args []string) error {
			t, err := transpiler.New(c.ErrOrStderr())
			if err != nil {
				return err
			}

			// Grouped by directory, because the constants a directory
			// declares are established once for every file in it.
			for _, group := range groupByDir(args) {
				siblings, err := readGob(group.dir)
				if err != nil {
					return err
				}
				if err := t.LoadGlobals(siblings); err != nil {
					return err
				}

				for _, path := range group.paths {
					source, name, err := read(c.InOrStdin(), path)
					if err != nil {
						return err
					}

					code, err := t.ToGo(source)
					if err != nil {
						return fmt.Errorf("%s: %w", name, err)
					}
					code = gofmt(c.ErrOrStderr(), name, code)

					if out == "" {
						fmt.Fprint(c.OutOrStdout(), code)
						continue
					}
					if err := write(c.ErrOrStderr(), out, name, code); err != nil {
						return err
					}
				}
			}
			return nil
		},
	}

	cmd.Flags().StringVarP(&out, "out", "o", "",
		"write .go files into this directory instead of stdout")
	return cmd
}

// A directory and the inputs that live in it, in the order they were given.
type dirGroup struct {
	dir   string
	paths []string
}

// groupByDir keeps the command-line order of first appearance, so output
// order is predictable. stdin has no directory and groups under "".
func groupByDir(paths []string) []dirGroup {
	var groups []dirGroup
	index := make(map[string]int)

	for _, p := range paths {
		dir := ""
		if p != "-" {
			if abs, err := filepath.Abs(p); err == nil {
				dir = filepath.Dir(abs)
			}
		}
		if i, seen := index[dir]; seen {
			groups[i].paths = append(groups[i].paths, p)
			continue
		}
		index[dir] = len(groups)
		groups = append(groups, dirGroup{dir: dir, paths: []string{p}})
	}
	return groups
}

// readGob returns the sources of every .gob file in dir. They carry the
// constant declarations that decide which bare uppercase names the transpiler
// treats as constants rather than types. An empty dir (stdin) has none.
func readGob(dir string) ([]string, error) {
	if dir == "" {
		return nil, nil
	}

	matches, err := filepath.Glob(filepath.Join(dir, "*.gob"))
	if err != nil {
		return nil, err
	}

	sources := make([]string, 0, len(matches))
	for _, m := range matches {
		b, err := os.ReadFile(m)
		if err != nil {
			return nil, err
		}
		sources = append(sources, string(b))
	}
	return sources, nil
}

// read returns a file's contents and the name to report it by. "-" is stdin,
// which has no name of its own, so it borrows one.
func read(stdin io.Reader, path string) (source, name string, err error) {
	if path == "-" {
		b, err := io.ReadAll(stdin)
		if err != nil {
			return "", "", fmt.Errorf("reading stdin: %w", err)
		}
		return string(b), "stdin", nil
	}

	b, err := os.ReadFile(path)
	if err != nil {
		return "", "", err
	}
	return string(b), path, nil
}

// write puts the Go in dir under the input's base name, with its extension
// swapped for .go.
func write(log io.Writer, dir, name, code string) error {
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return err
	}
	base := strings.TrimSuffix(filepath.Base(name), filepath.Ext(name)) + ".go"
	target := filepath.Join(dir, base)
	if err := os.WriteFile(target, []byte(code), 0o644); err != nil {
		return err
	}
	fmt.Fprintln(log, target)
	return nil
}

// gofmt formats the transpiled Go the way gofmt would. go/format is the same
// code the gofmt command runs, so this needs no Go toolchain on the machine
// -- which matters, because carrying its own Ruby is the point of this
// binary and shelling out for formatting would undo that.
//
// Output that does not parse is returned as it came, with a note: the
// transpiler's own output is more useful to look at than a formatter error.
func gofmt(log io.Writer, name, code string) string {
	formatted, err := format.Source([]byte(code))
	if err != nil {
		fmt.Fprintf(log, "gob: %s: left unformatted (%v)\n", name, err)
		return code
	}
	return string(formatted)
}
