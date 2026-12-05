// gob transpiles Ruby to Go.
//
// The binary carries its own Ruby: mruby compiled to wasm and translated to
// Go, with the transpiler embedded as source. Nothing is installed, nothing
// is linked, and there is no Ruby on the machine.
package main

import (
	"fmt"
	"os"

	"github.com/n-at-han-k/gob/cmd"
	"github.com/spf13/cobra"
)

// Set at link time: -ldflags "-X main.Version=..."
var Version = "dev"

func main() {
	root := &cobra.Command{
		Use:           "gob",
		Short:         "gob - a Ruby -> Go transpiler",
		SilenceUsage:  true,
		SilenceErrors: true,
	}

	root.AddCommand(cmd.Transpile())
	root.AddCommand(cmd.Version(Version))

	if err := root.Execute(); err != nil {
		fmt.Fprintln(os.Stderr, "gob:", err)
		os.Exit(1)
	}
}
