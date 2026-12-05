package main

import (
	"os"

	"github.com/spf13/cobra"
)

func newFmtCmd() *cobra.Command {
	cmd := &cobra.Command{
		Use:   "fmt [PATH...]",
		Short: "Format Gob source in place",
		RunE: func(cmd *cobra.Command, args []string) error {
			return runFmt(args)
		},
	}

	return cmd
}

func runFmt(paths []string) error {
	files, err := filesFrom(paths...)
	if err != nil {
		return err
	}

	for _, file := range files {
		source, _, err := readSource(file)
		if err != nil {
			return err
		}

		formatted := autocorrect(source)

		if file == "-" {
			if _, err := os.Stdout.WriteString(formatted); err != nil {
				return err
			}
			continue
		}

		if formatted != source {
			if err := os.WriteFile(file, []byte(formatted), 0o644); err != nil {
				return err
			}
		}
	}

	return nil
}

func autocorrect(source string) string {
	// No validation cops are currently enabled; return source unchanged.
	return source
}
