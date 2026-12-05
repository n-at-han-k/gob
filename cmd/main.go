package main

import (
	"fmt"
	"os"

	"github.com/spf13/cobra"
)

func main() {
	root := &cobra.Command{
		Use:           "gob",
		Short:         "Transpile Gob source to Go",
		Long:          gobby + "\nTranspile Gob source to Go.",
		SilenceUsage:  true,
		SilenceErrors: true,
	}

	root.AddCommand(newBuildCmd())
	root.AddCommand(newCompletionCmd(root))
	root.AddCommand(newFmtCmd())
	root.AddCommand(newRunCmd())
	root.AddCommand(newTranspileCmd())
	root.AddCommand(newVetCmd())
	root.AddCommand(newVersionCmd())

	if err := root.Execute(); err != nil {
		fmt.Fprintln(os.Stderr, "gob:", err)
		os.Exit(1)
	}
}
