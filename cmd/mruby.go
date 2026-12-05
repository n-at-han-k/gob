package main

import (
	"fmt"
	"strconv"

	mruby "github.com/dewasm/go-mruby-pure"
)

func transpileToGo(source string) (string, error) {
	vm, err := mruby.New()
	if err != nil {
		return "", err
	}
	if _, err := vm.LoadIrep(bundle); err != nil {
		return "", err
	}
	v, err := vm.Eval(fmt.Sprintf("Gob.transpile_to_go(%s)", strconv.Quote(source)))
	if err != nil {
		return "", err
	}
	s, err := v.AsString()
	if err != nil {
		return "", err
	}
	return s, nil
}
