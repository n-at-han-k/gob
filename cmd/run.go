package main

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"

	"github.com/spf13/cobra"
)

func newRunCmd() *cobra.Command {
	cmd := &cobra.Command{
		Use:                "run FILE [ARGS...]",
		Short:              "Transpile and run a Gob program",
		Args:               cobra.MinimumNArgs(1),
		DisableFlagParsing: true,
		RunE: func(cmd *cobra.Command, args []string) error {
			file := args[0]
			programArgs := args[1:]
			return runGob(file, programArgs)
		},
	}

	return cmd
}

func runGob(file string, programArgs []string) error {
	source, path, err := readSource(file)
	if err != nil {
		return err
	}
	goSource, err := transpileSource(source, path)
	if err != nil {
		return err
	}

	dir, err := os.MkdirTemp("", "gob-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(dir)

	mainFile := filepath.Join(dir, "main.go")
	if err := os.WriteFile(mainFile, []byte(goSource), 0o644); err != nil {
		return err
	}

	goArgs := append([]string{"run", mainFile}, programArgs...)
	c := exec.Command("go", goArgs...)
	c.Stdin = os.Stdin
	c.Stdout = os.Stdout
	c.Stderr = os.Stderr
	c.Env = os.Environ()
	if err := c.Run(); err != nil {
		if exitErr, ok := err.(*exec.ExitError); ok {
			os.Exit(exitErr.ExitCode())
		}
		return fmt.Errorf("go run: %w", err)
	}
	return nil
}
