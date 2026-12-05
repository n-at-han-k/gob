package main

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"

	"github.com/spf13/cobra"
)

func newBuildCmd() *cobra.Command {
	var output string

	cmd := &cobra.Command{
		Use:   "build FILE",
		Short: "Transpile and build a Gob program",
		Args:  cobra.ExactArgs(1),
		RunE: func(cmd *cobra.Command, args []string) error {
			return runBuild(args[0], output)
		},
	}

	cmd.Flags().StringVarP(&output, "output", "o", "", "Write binary to FILE")
	return cmd
}

func runBuild(file string, output string) error {
	source, path, err := readSource(file)
	if err != nil {
		return err
	}
	goSource, err := transpileSource(source, path)
	if err != nil {
		return err
	}

	if output == "" {
		if file == "-" {
			output = "gob"
		} else {
			base := filepath.Base(file)
			output = strings.TrimSuffix(base, ".gob")
		}
	}

	if dir := filepath.Dir(output); dir != "." && dir != "" {
		if err := os.MkdirAll(dir, 0o755); err != nil {
			return err
		}
	}

	absOutput, err := filepath.Abs(output)
	if err != nil {
		return err
	}

	tmpDir, err := os.MkdirTemp("", "gob-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(tmpDir)

	mainFile := filepath.Join(tmpDir, "main.go")
	if err := os.WriteFile(mainFile, []byte(goSource), 0o644); err != nil {
		return err
	}

	c := exec.Command("go", "build", "-o", absOutput, mainFile)
	c.Stdin = os.Stdin
	c.Stdout = os.Stdout
	c.Stderr = os.Stderr
	c.Env = os.Environ()
	if err := c.Run(); err != nil {
		if exitErr, ok := err.(*exec.ExitError); ok {
			os.Exit(exitErr.ExitCode())
		}
		return fmt.Errorf("go build: %w", err)
	}
	return nil
}
