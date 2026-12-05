package main

import (
	"fmt"
	"io"
)

func renderError(w io.Writer, err error) {
	if err == nil {
		return
	}
	fmt.Fprintf(w, "gob: %s\n", err.Error())
}
