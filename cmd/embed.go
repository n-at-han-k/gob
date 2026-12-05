package main

import _ "embed"

//go:embed bundle.mrb
var bundle []byte

//go:embed gobby.txt
var gobby string
