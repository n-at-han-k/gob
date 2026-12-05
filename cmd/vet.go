package main

import "github.com/spf13/cobra"

func newVetCmd() *cobra.Command {
	cmd := &cobra.Command{
		Use:   "vet [PATH...]",
		Short: "Validate Gob source",
		RunE: func(cmd *cobra.Command, args []string) error {
			// no-op
			return nil
		},
	}

	return cmd
}
