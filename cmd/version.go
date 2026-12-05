package cmd

import (
	"fmt"

	"github.com/n-at-han-k/gob/transpiler"
	"github.com/spf13/cobra"
)

// Version is `gob version`. The binary's own version is set at link time;
// the transpiler's comes from the embedded bundle, which is this repo's
// lib/gob/version.rb, so the two can be told apart.
func Version(binary string) *cobra.Command {
	return &cobra.Command{
		Use:   "version",
		Short: "Print the version",
		Args:  cobra.NoArgs,
		RunE: func(c *cobra.Command, args []string) error {
			fmt.Fprintf(c.OutOrStdout(), "gob %s\n", binary)

			t, err := transpiler.New(c.ErrOrStderr())
			if err != nil {
				return err
			}
			v, err := t.Version()
			if err != nil {
				return err
			}
			fmt.Fprintf(c.OutOrStdout(), "transpiler %s\n", v)
			return nil
		},
	}
}
