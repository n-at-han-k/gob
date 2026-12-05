package main

import (
	"fmt"

	"github.com/spf13/cobra"
)

func newTranspileCmd() *cobra.Command {
	var output string

	cmd := &cobra.Command{
		Use:   "transpile [PATH...]",
		Short: "Transpile Gob source to Go",
		RunE: func(cmd *cobra.Command, args []string) error {
			if len(args) == 0 {
				args = []string{"."}
			}
			_ = output
			for _, path := range args {
				fmt.Println("transpile:", path)
			}
			return nil
		},
	}

	cmd.Flags().StringVarP(&output, "output", "o", "", "Write Go to FILE, or to DIR for a directory of input")
	return cmd
}
