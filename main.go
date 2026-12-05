package main

import (
	_ "embed"
	"fmt"
	"os"

	mruby "github.com/dewasm/go-mruby-pure"
	"github.com/spf13/cobra"
)

//go:embed bundle.mrb
var bundle []byte

func main() {
	root := &cobra.Command{
		Use: "gob",
		RunE: func(cmd *cobra.Command, args []string) error {
			vm, err := mruby.New()
			if err != nil {
				return err
			}
			if _, err := vm.LoadIrep(bundle); err != nil {
				return err
			}
			v, err := vm.Eval(`Gob.transpile_to_go("x = 1")`)
			if err != nil {
				return err
			}
			s, err := v.AsString()
			if err != nil {
				return err
			}
			fmt.Print(s)
			return nil
		},
	}

	if err := root.Execute(); err != nil {
		fmt.Fprintln(os.Stderr, "gob:", err)
		os.Exit(1)
	}
}
