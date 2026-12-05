package main

import (
	"fmt"

	"github.com/spf13/cobra"
)

func newRunCmd() *cobra.Command {
	cmd := &cobra.Command{
		Use:   "run FILE [ARGS...]",
		Short: "Transpile and run a Gob program",
		Args:  cobra.MinimumNArgs(1),
		RunE: func(cmd *cobra.Command, args []string) error {
			file := args[0]
			programArgs := args[1:]
			fmt.Println("run:", file, programArgs)
			return nil
		},
	}

	return cmd
}
