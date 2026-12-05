package main

import (
	"fmt"

	"github.com/spf13/cobra"
)

func newBuildCmd() *cobra.Command {
	var output string

	cmd := &cobra.Command{
		Use:   "build FILE",
		Short: "Transpile and build a Gob program",
		Args:  cobra.ExactArgs(1),
		RunE: func(cmd *cobra.Command, args []string) error {
			file := args[0]
			_ = output
			fmt.Println("build:", file)
			return nil
		},
	}

	cmd.Flags().StringVarP(&output, "output", "o", "", "Write binary to FILE")
	return cmd
}
