module github.com/n-at-han-k/gob

go 1.24

// Not part of this module:
//
//   refs  reference checkouts of other projects, the Go tree among them,
//         some carrying relative imports that module mode rejects
//   test  the transpiler's fixtures -- Go that gob produced, with its own
//         third-party imports
//   ext   the gipper and goformatter helpers, each built on its own
//   hack  scratch programs
ignore (
	ext
	hack
	refs
	test
)

require (
	github.com/dewasm/go-mruby-pure v0.0.0
	github.com/spf13/cobra v1.10.2
)

require (
	github.com/inconshreveable/mousetrap v1.1.0 // indirect
	github.com/spf13/pflag v1.0.9 // indirect
)

replace github.com/dewasm/go-mruby-pure => ./go-mruby-pure
