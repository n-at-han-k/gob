package main

import (
	"fmt"
	"go/format"
	"os"
	"path/filepath"
	"strings"

	"github.com/spf13/cobra"
)

func newTranspileCmd() *cobra.Command {
	var output string

	cmd := &cobra.Command{
		Use:   "transpile [PATH...]",
		Short: "Transpile Gob source to Go",
		RunE: func(cmd *cobra.Command, args []string) error {
			return runTranspile(args, output)
		},
	}

	cmd.Flags().StringVarP(&output, "output", "o", "", "Write Go to FILE, or to DIR for a directory of input")
	return cmd
}

type transpileInput struct {
	file     string
	relative string
}

func runTranspile(paths []string, output string) error {
	inputs, isTree, err := transpileInputs(paths)
	if err != nil {
		return err
	}

	if len(inputs) == 1 && !isTree {
		file := inputs[0].file
		source, path, err := readSource(file)
		if err != nil {
			return err
		}
		goSource, err := transpileSource(source, path)
		if err != nil {
			return err
		}
		return writeOutput(goSource, output)
	}

	for _, in := range inputs {
		source, path, err := readSource(in.file)
		if err != nil {
			return err
		}
		goSource, err := transpileSource(source, path)
		if err != nil {
			return err
		}
		dest, err := transpileDestination(in.file, in.relative, output)
		if err != nil {
			return err
		}
		if err := writeOutput(goSource, dest); err != nil {
			return err
		}
	}
	return nil
}

func transpileInputs(paths []string) ([]transpileInput, bool, error) {
	if len(paths) == 0 {
		paths = []string{"."}
	}
	isTree := false
	for _, p := range paths {
		if p == "-" {
			continue
		}
		info, err := os.Stat(p)
		if err == nil && info.IsDir() {
			isTree = true
			break
		}
	}

	seen := map[string]bool{}
	var out []transpileInput
	for _, p := range paths {
		if p == "-" {
			if seen[p] {
				continue
			}
			seen[p] = true
			out = append(out, transpileInput{file: p, relative: "stdin.gob"})
			continue
		}
		info, err := os.Stat(p)
		if err != nil {
			return nil, false, err
		}
		if info.IsDir() {
			matches, err := expandPath(p)
			if err != nil {
				return nil, false, err
			}
			for _, file := range matches {
				if seen[file] {
					continue
				}
				seen[file] = true
				rel, err := filepath.Rel(p, file)
				if err != nil {
					return nil, false, err
				}
				out = append(out, transpileInput{file: file, relative: rel})
			}
		} else {
			if seen[p] {
				continue
			}
			seen[p] = true
			out = append(out, transpileInput{file: p, relative: filepath.Base(p)})
		}
	}
	return out, isTree, nil
}

func transpileDestination(file, relative, output string) (string, error) {
	if output == "" {
		return strings.TrimSuffix(file, ".gob") + ".go", nil
	}
	goRel := strings.TrimSuffix(relative, ".gob") + ".go"
	dest := filepath.Join(output, goRel)
	if err := os.MkdirAll(filepath.Dir(dest), 0o755); err != nil {
		return "", err
	}
	return dest, nil
}

func transpileSource(source, path string) (string, error) {
	goSource, err := transpileToGo(source)
	if err != nil {
		return "", fmt.Errorf("transpile %s: %w", path, err)
	}
	formatted, err := format.Source([]byte(goSource))
	if err != nil {
		// If gofmt fails, return the unformatted source (better than losing it)
		return goSource, nil
	}
	return string(formatted), nil
}
