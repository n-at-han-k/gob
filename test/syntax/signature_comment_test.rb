# frozen_string_literal: true

require_relative "support/syntax_test"
require "gob/transpilation/runner"

class SignatureCommentTest < SyntaxTest
  def parse(text)
    obj = Object.new
    obj.extend(Gob::Transpilation::Runner::DefinitionNodes)
    obj.parse_signature_comment(text)
  end

  # The Go function signature a gob definition transpiles into: the opening
  # line and the closing brace.
  # ---
  def signature(gob)
    go = transpile("module Main\n#{gob}end\n")
    go[/^func [^\n]*\n\}\n/]
  end

  def test_empty_signature
    assert_equal({ params: [], returns: [] }, parse("# "))

    input = signature(<<-'INPUT')
def f # 
end
INPUT

    output = <<-'OUTPUT'
func f() {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_no_params_no_return
    assert_equal({ params: [], returns: [] }, parse("# ()"))

    input = signature(<<-'INPUT')
def f # ()
end
INPUT

    output = <<-'OUTPUT'
func f() {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_params_only_outer_parens
    assert_equal({ params: ["int", "string"], returns: [] }, parse("# (int, string)"))

    input = signature(<<-'INPUT')
def f(a, b) # (int, string)
end
INPUT

    output = <<-'OUTPUT'
func f(a int, b string) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_single_return
    assert_equal({ params: ["int", "int"], returns: [{ name: nil, type: "int" }] }, parse("# (int, int) -> int"))

    input = signature(<<-'INPUT')
def f(a, b) # (int, int) -> int
end
INPUT

    output = <<-'OUTPUT'
func f(a int, b int) int {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_multiple_returns
    assert_equal(
      { params: ["[]byte"], returns: [{ name: nil, type: "int" }, { name: nil, type: "error" }] },
      parse("# ([]byte) -> (int, error)")
    )

    input = signature(<<-'INPUT')
def f(a) # ([]byte) -> (int, error)
end
INPUT

    output = <<-'OUTPUT'
func f(a []byte) (int, error) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_named_return
    assert_equal(
      { params: ["string"], returns: [{ name: "n", type: "int" }, { name: "err", type: "error" }] },
      parse("# (string) -> (n int, err error)")
    )

    input = signature(<<-'INPUT')
def f(a) # (string) -> (n int, err error)
end
INPUT

    output = <<-'OUTPUT'
func f(a string) (n int, err error) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_void_return_arrow_empty_parens
    assert_equal({ params: ["int"], returns: [] }, parse("# (int) -> ()"))

    input = signature(<<-'INPUT')
def f(a) # (int) -> ()
end
INPUT

    output = <<-'OUTPUT'
func f(a int) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_func_typed_param_with_return
    assert_equal(
      { params: ["func(Event)"], returns: [{ name: nil, type: "error" }] },
      parse("# func(Event) -> error")
    )

    input = signature(<<-'INPUT')
def f(a) # func(Event) -> error
end
INPUT

    output = <<-'OUTPUT'
func f(a func(Event)) error {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_func_typed_param_void
    assert_equal(
      { params: ["context.Context", "string", "func(directory.Event)"], returns: [] },
      parse("# context.Context, string, func(directory.Event) -> ()")
    )

    input = signature(<<-'INPUT')
def f(a, b, c) # context.Context, string, func(directory.Event) -> ()
end
INPUT

    output = <<-'OUTPUT'
func f(a context.Context, b string, c func(directory.Event)) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_func_param_with_multiple_args
    assert_equal(
      { params: ["func(int, string) bool"], returns: [] },
      parse("# func(int, string) bool -> ()")
    )

    input = signature(<<-'INPUT')
def f(a) # func(int, string) bool -> ()
end
INPUT

    output = <<-'OUTPUT'
func f(a func(int, string) bool) {
}
OUTPUT

    assert_equal(input, output)
  end

  # A comma inside a nested type must not be read as a parameter separator.
  # The outer-parens form used to split `func(string, webdav.FileInfo)` into
  # `func(string` and `webdav.FileInfo)`, emitting Go with an unmatched paren.
  def test_func_param_with_multiple_args_inside_outer_parens
    assert_equal(
      { params: ["context.Context", "string", "func(string, webdav.FileInfo)"], returns: [{ name: nil, type: "error" }] },
      parse("# (context.Context, string, func(string, webdav.FileInfo)) -> error")
    )

    input = signature(<<-'INPUT')
def f(a, b, c) # (context.Context, string, func(string, webdav.FileInfo)) -> error
end
INPUT

    output = <<-'OUTPUT'
func f(a context.Context, b string, c func(string, webdav.FileInfo)) error {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_func_param_with_multiple_args_not_last_inside_outer_parens
    assert_equal(
      { params: ["func(int, string)", "error"], returns: [{ name: nil, type: "error" }] },
      parse("# (func(int, string), error) -> error")
    )

    input = signature(<<-'INPUT')
def f(a, b) # (func(int, string), error) -> error
end
INPUT

    output = <<-'OUTPUT'
func f(a func(int, string), b error) error {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_nested_func_param_inside_outer_parens
    assert_equal(
      { params: ["func(func(int, int) int)"], returns: [{ name: nil, type: "error" }] },
      parse("# (func(func(int, int) int)) -> error")
    )

    input = signature(<<-'INPUT')
def f(a) # (func(func(int, int) int)) -> error
end
INPUT

    output = <<-'OUTPUT'
func f(a func(func(int, int) int)) error {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_generic_brackets_with_multiple_type_args_param
    assert_equal(
      { params: ["iter.Seq2[int, string]"], returns: [{ name: nil, type: "error" }] },
      parse("# (iter.Seq2[int, string]) -> error")
    )

    input = signature(<<-'INPUT')
def f(a) # (iter.Seq2[int, string]) -> error
end
INPUT

    output = <<-'OUTPUT'
func f(a iter.Seq2[int, string]) error {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_generic_brackets_with_multiple_type_args_return
    assert_equal(
      { params: [], returns: [{ name: nil, type: "iter.Seq2[string, int]" }, { name: nil, type: "error" }] },
      parse("# () -> (iter.Seq2[string, int], error)")
    )

    input = signature(<<-'INPUT')
def f # () -> (iter.Seq2[string, int], error)
end
INPUT

    output = <<-'OUTPUT'
func f() (iter.Seq2[string, int], error) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_map_param_with_func_value_containing_comma
    assert_equal(
      { params: ["map[string]func(int, int)"], returns: [{ name: nil, type: "error" }] },
      parse("# (map[string]func(int, int)) -> error")
    )

    input = signature(<<-'INPUT')
def f(a) # (map[string]func(int, int)) -> error
end
INPUT

    output = <<-'OUTPUT'
func f(a map[string]func(int, int)) error {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_variadic_param
    assert_equal(
      { params: ["[]byte", "...KSUID"], returns: [{ name: nil, type: "CompressedSet" }] },
      parse("# ([]byte, ...KSUID) -> CompressedSet")
    )

    input = signature(<<-'INPUT')
def f(a, b) # ([]byte, ...KSUID) -> CompressedSet
end
INPUT

    output = <<-'OUTPUT'
func f(a []byte, b ...KSUID) CompressedSet {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_pointer_and_slice_types
    assert_equal(
      { params: ["*http.Request", "error"], returns: [{ name: nil, type: "*http.Request" }, { name: nil, type: "interface{}" }] },
      parse("# (*http.Request, error) -> (*http.Request, interface{})")
    )

    input = signature(<<-'INPUT')
def f(a, b) # (*http.Request, error) -> (*http.Request, interface{})
end
INPUT

    output = <<-'OUTPUT'
func f(a *http.Request, b error) (*http.Request, interface{}) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_generic_brackets
    assert_equal(
      { params: [], returns: [{ name: nil, type: "iter.Seq[int]" }] },
      parse("# () -> iter.Seq[int]")
    )

    input = signature(<<-'INPUT')
def f # () -> iter.Seq[int]
end
INPUT

    output = <<-'OUTPUT'
func f() iter.Seq[int] {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_no_outer_parens_form
    assert_equal(
      { params: ["int", "int"], returns: [{ name: nil, type: "int" }] },
      parse("# int, int -> int")
    )

    input = signature(<<-'INPUT')
def f(a, b) # int, int -> int
end
INPUT

    output = <<-'OUTPUT'
func f(a int, b int) int {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__chi_router_string_http_filesystem_
    assert_equal({params: ["chi.Router", "string", "http.FileSystem"], returns: []}, parse("# (chi.Router, string, http.FileSystem)"))

    input = signature(<<-'INPUT')
def f(a, b, c) # (chi.Router, string, http.FileSystem)
end
INPUT

    output = <<-'OUTPUT'
func f(a chi.Router, b string, c http.FileSystem) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__http_handler
    assert_equal({params: [], returns: [{name: nil, type: "http.Handler"}]}, parse("# -> http.Handler"))

    input = signature(<<-'INPUT')
def f # -> http.Handler
end
INPUT

    output = <<-'OUTPUT'
func f() http.Handler {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__chi_router_
    assert_equal({params: ["chi.Router"], returns: []}, parse("# (chi.Router)"))

    input = signature(<<-'INPUT')
def f(a) # (chi.Router)
end
INPUT

    output = <<-'OUTPUT'
func f(a chi.Router) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__string_string_http_handler_error
    assert_equal({params: ["string", "string", "http.Handler"], returns: [{name: nil, type: "error"}]}, parse("# (string, string, http.Handler) -> error"))

    input = signature(<<-'INPUT')
def f(a, b, c) # (string, string, http.Handler) -> error
end
INPUT

    output = <<-'OUTPUT'
func f(a string, b string, c http.Handler) error {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__chi_router
    assert_equal({params: [], returns: [{name: nil, type: "chi.Router"}]}, parse("# -> chi.Router"))

    input = signature(<<-'INPUT')
def f # -> chi.Router
end
INPUT

    output = <<-'OUTPUT'
func f() chi.Router {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__string_func_http_handler_http_handler
    assert_equal({params: ["string"], returns: [{name: nil, type: "func(http.Handler) http.Handler"}]}, parse("# (string) -> func(http.Handler) http.Handler"))

    input = signature(<<-'INPUT')
def f(a) # (string) -> func(http.Handler) http.Handler
end
INPUT

    output = <<-'OUTPUT'
func f(a string) func(http.Handler) http.Handler {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__http_handler_http_handler
    assert_equal({params: ["http.Handler"], returns: [{name: nil, type: "http.Handler"}]}, parse("# (http.Handler) -> http.Handler"))

    input = signature(<<-'INPUT')
def f(a) # (http.Handler) -> http.Handler
end
INPUT

    output = <<-'OUTPUT'
func f(a http.Handler) http.Handler {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__data_article_article
    assert_equal({params: ["*data.Article"], returns: [{name: nil, type: "*Article"}]}, parse("# (*data.Article) -> *Article"))

    input = signature(<<-'INPUT')
def f(a) # (*data.Article) -> *Article
end
INPUT

    output = <<-'OUTPUT'
func f(a *data.Article) *Article {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__chan_bool_
    assert_equal({params: ["chan bool"], returns: []}, parse("# (chan bool)"))

    input = signature(<<-'INPUT')
def f(a) # (chan bool)
end
INPUT

    output = <<-'OUTPUT'
func f(a chan bool) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__func_int
    assert_equal({params: [], returns: [{name: nil, type: "func() int"}]}, parse("# -> func() int"))

    input = signature(<<-'INPUT')
def f # -> func() int
end
INPUT

    output = <<-'OUTPUT'
func f() func() int {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__string_os_file
    assert_equal({params: ["string"], returns: [{name: nil, type: "*os.File"}]}, parse("# (string) -> *os.File"))

    input = signature(<<-'INPUT')
def f(a) # (string) -> *os.File
end
INPUT

    output = <<-'OUTPUT'
func f(a string) *os.File {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__os_file_
    assert_equal({params: ["*os.File"], returns: []}, parse("# (*os.File)"))

    input = signature(<<-'INPUT')
def f(a) # (*os.File)
end
INPUT

    output = <<-'OUTPUT'
func f(a *os.File) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__error_
    assert_equal({params: ["error"], returns: []}, parse("# (error)"))

    input = signature(<<-'INPUT')
def f(a) # (error)
end
INPUT

    output = <<-'OUTPUT'
func f(a error) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__string_
    assert_equal({params: ["string"], returns: []}, parse("# (string)"))

    input = signature(<<-'INPUT')
def f(a) # (string)
end
INPUT

    output = <<-'OUTPUT'
func f(a string) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__string_fs_direntry_error_error
    assert_equal({params: ["string", "fs.DirEntry", "error"], returns: [{name: nil, type: "error"}]}, parse("# (string, fs.DirEntry, error) -> error"))

    input = signature(<<-'INPUT')
def f(a, b, c) # (string, fs.DirEntry, error) -> error
end
INPUT

    output = <<-'OUTPUT'
func f(a string, b fs.DirEntry, c error) error {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__int_error
    assert_equal({params: ["int"], returns: [{name: nil, type: "error"}]}, parse("# (int) -> error"))

    input = signature(<<-'INPUT')
def f(a) # (int) -> error
end
INPUT

    output = <<-'OUTPUT'
func f(a int) error {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__int_int_int_int
    assert_equal({params: ["int", "int", "int"], returns: [{name: nil, type: "int"}]}, parse("# (int, int, int) -> int"))

    input = signature(<<-'INPUT')
def f(a, b, c) # (int, int, int) -> int
end
INPUT

    output = <<-'OUTPUT'
func f(a int, b int, c int) int {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__int
    assert_equal({params: [], returns: [{name: nil, type: "int"}]}, parse("# -> int"))

    input = signature(<<-'INPUT')
def f # -> int
end
INPUT

    output = <<-'OUTPUT'
func f() int {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__int_int_
    assert_equal({params: [], returns: [{name: nil, type: "int"}, {name: nil, type: "int"}]}, parse("# -> (int, int)"))

    input = signature(<<-'INPUT')
def f # -> (int, int)
end
INPUT

    output = <<-'OUTPUT'
func f() (int, int) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__int_
    assert_equal({params: ["int"], returns: []}, parse("# (int)"))

    input = signature(<<-'INPUT')
def f(a) # (int)
end
INPUT

    output = <<-'OUTPUT'
func f(a int) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__int_
    assert_equal({params: ["*int"], returns: []}, parse("# (*int)"))

    input = signature(<<-'INPUT')
def f(a) # (*int)
end
INPUT

    output = <<-'OUTPUT'
func f(a *int) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__rune_
    assert_equal({params: ["rune"], returns: []}, parse("# (rune)"))

    input = signature(<<-'INPUT')
def f(a) # (rune)
end
INPUT

    output = <<-'OUTPUT'
func f(a rune) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__string_person
    assert_equal({params: ["string"], returns: [{name: nil, type: "*person"}]}, parse("# (string) -> *person"))

    input = signature(<<-'INPUT')
def f(a) # (string) -> *person
end
INPUT

    output = <<-'OUTPUT'
func f(a string) *person {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__net_conn_
    assert_equal({params: ["net.Conn"], returns: []}, parse("# (net.Conn)"))

    input = signature(<<-'INPUT')
def f(a) # (net.Conn)
end
INPUT

    output = <<-'OUTPUT'
func f(a net.Conn) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__int_chan_int_chan_int_
    assert_equal({params: ["int", "<-chan int", "chan<- int"], returns: []}, parse("# (int, <-chan int, chan<- int)"))

    input = signature(<<-'INPUT')
def f(a, b, c) # (int, <-chan int, chan<- int)
end
INPUT

    output = <<-'OUTPUT'
func f(a int, b <-chan int, c chan<- int) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__byte_byte
    assert_equal({params: ["byte"], returns: [{name: nil, type: "byte"}]}, parse("# (byte) -> byte"))

    input = signature(<<-'INPUT')
def f(a) # (byte) -> byte
end
INPUT

    output = <<-'OUTPUT'
func f(a byte) byte {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__ksuid_ksuid_
    assert_equal({params: ["ksuid.KSUID"], returns: []}, parse("# (ksuid.KSUID)"))

    input = signature(<<-'INPUT')
def f(a) # (ksuid.KSUID)
end
INPUT

    output = <<-'OUTPUT'
func f(a ksuid.KSUID) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__byte_byte
    assert_equal({params: ["[]byte"], returns: [{name: nil, type: "[]byte"}]}, parse("# ([]byte) -> []byte"))

    input = signature(<<-'INPUT')
def f(a) # ([]byte) -> []byte
end
INPUT

    output = <<-'OUTPUT'
func f(a []byte) []byte {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__string_error
    assert_equal({params: ["string"], returns: [{name: nil, type: "error"}]}, parse("# (string) -> error"))

    input = signature(<<-'INPUT')
def f(a) # (string) -> error
end
INPUT

    output = <<-'OUTPUT'
func f(a string) error {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__byte_error_
    assert_equal({params: [], returns: [{name: nil, type: "[]byte"}, {name: nil, type: "error"}]}, parse("# () -> ([]byte, error)"))

    input = signature(<<-'INPUT')
def f # () -> ([]byte, error)
end
INPUT

    output = <<-'OUTPUT'
func f() ([]byte, error) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__byte_error
    assert_equal({params: ["[]byte"], returns: [{name: nil, type: "error"}]}, parse("# ([]byte) -> error"))

    input = signature(<<-'INPUT')
def f(a) # ([]byte) -> error
end
INPUT

    output = <<-'OUTPUT'
func f(a []byte) error {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__driver_value_error_
    assert_equal({params: [], returns: [{name: nil, type: "driver.Value"}, {name: nil, type: "error"}]}, parse("# () -> (driver.Value, error)"))

    input = signature(<<-'INPUT')
def f # () -> (driver.Value, error)
end
INPUT

    output = <<-'OUTPUT'
func f() (driver.Value, error) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__interface_error
    assert_equal({params: ["interface{}"], returns: [{name: nil, type: "error"}]}, parse("# (interface{}) -> error"))

    input = signature(<<-'INPUT')
def f(a) # (interface{}) -> error
end
INPUT

    output = <<-'OUTPUT'
func f(a interface{}) error {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__string_ksuid
    assert_equal({params: ["string"], returns: [{name: nil, type: "KSUID"}]}, parse("# (string) -> KSUID"))

    input = signature(<<-'INPUT')
def f(a) # (string) -> KSUID
end
INPUT

    output = <<-'OUTPUT'
func f(a string) KSUID {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__time_time_uint32
    assert_equal({params: ["time.Time"], returns: [{name: nil, type: "uint32"}]}, parse("# (time.Time) -> uint32"))

    input = signature(<<-'INPUT')
def f(a) # (time.Time) -> uint32
end
INPUT

    output = <<-'OUTPUT'
func f(a time.Time) uint32 {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__uint32_time_time
    assert_equal({params: ["uint32"], returns: [{name: nil, type: "time.Time"}]}, parse("# (uint32) -> time.Time"))

    input = signature(<<-'INPUT')
def f(a) # (uint32) -> time.Time
end
INPUT

    output = <<-'OUTPUT'
func f(a uint32) time.Time {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__ksuid_ksuid_err_error_
    assert_equal({params: [], returns: [{name: "ksuid", type: "KSUID"}, {name: "err", type: "error"}]}, parse("# () -> (ksuid KSUID, err error)"))

    input = signature(<<-'INPUT')
def f # () -> (ksuid KSUID, err error)
end
INPUT

    output = <<-'OUTPUT'
func f() (ksuid KSUID, err error) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__byte_ksuid
    assert_equal({params: ["[]byte"], returns: [{name: nil, type: "KSUID"}]}, parse("# ([]byte) -> KSUID"))

    input = signature(<<-'INPUT')
def f(a) # ([]byte) -> KSUID
end
INPUT

    output = <<-'OUTPUT'
func f(a []byte) KSUID {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__io_reader_
    assert_equal({params: ["io.Reader"], returns: []}, parse("# (io.Reader)"))

    input = signature(<<-'INPUT')
def f(a) # (io.Reader)
end
INPUT

    output = <<-'OUTPUT'
func f(a io.Reader) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__ksuid_
    assert_equal({params: ["[]KSUID"], returns: []}, parse("# ([]KSUID)"))

    input = signature(<<-'INPUT')
def f(a) # ([]KSUID)
end
INPUT

    output = <<-'OUTPUT'
func f(a []KSUID) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__ksuid_bool
    assert_equal({params: ["[]KSUID"], returns: [{name: nil, type: "bool"}]}, parse("# ([]KSUID) -> bool"))

    input = signature(<<-'INPUT')
def f(a) # ([]KSUID) -> bool
end
INPUT

    output = <<-'OUTPUT'
func f(a []KSUID) bool {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__ksuid_int_int_
    assert_equal({params: ["[]KSUID", "int", "int"], returns: []}, parse("# ([]KSUID, int, int)"))

    input = signature(<<-'INPUT')
def f(a, b, c) # ([]KSUID, int, int)
end
INPUT

    output = <<-'OUTPUT'
func f(a []KSUID, b int, c int) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__r_io_reader_err_error_
    assert_equal({params: [], returns: [{name: "r", type: "io.Reader"}, {name: "err", type: "error"}]}, parse("# () -> (r io.Reader, err error)"))

    input = signature(<<-'INPUT')
def f # () -> (r io.Reader, err error)
end
INPUT

    output = <<-'OUTPUT'
func f() (r io.Reader, err error) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__seed_int64_err_error_
    assert_equal({params: [], returns: [{name: "seed", type: "int64"}, {name: "err", type: "error"}]}, parse("# () -> (seed int64, err error)"))

    input = signature(<<-'INPUT')
def f # () -> (seed int64, err error)
end
INPUT

    output = <<-'OUTPUT'
func f() (seed int64, err error) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__ksuid_error_
    assert_equal({params: [], returns: [{name: nil, type: "KSUID"}, {name: nil, type: "error"}]}, parse("# () -> (KSUID, error)"))

    input = signature(<<-'INPUT')
def f # () -> (KSUID, error)
end
INPUT

    output = <<-'OUTPUT'
func f() (KSUID, error) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__min_ksuid_max_ksuid_
    assert_equal({params: [], returns: [{name: "min", type: "KSUID"}, {name: "max", type: "KSUID"}]}, parse("# () -> (min KSUID, max KSUID)"))

    input = signature(<<-'INPUT')
def f # () -> (min KSUID, max KSUID)
end
INPUT

    output = <<-'OUTPUT'
func f() (min KSUID, max KSUID) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__bytes_buffer_
    assert_equal({params: ["*bytes.Buffer"], returns: []}, parse("# (*bytes.Buffer)"))

    input = signature(<<-'INPUT')
def f(a) # (*bytes.Buffer)
end
INPUT

    output = <<-'OUTPUT'
func f(a *bytes.Buffer) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__ksuid_compressedset
    assert_equal({params: ["...KSUID"], returns: [{name: nil, type: "CompressedSet"}]}, parse("# (...KSUID) -> CompressedSet"))

    input = signature(<<-'INPUT')
def f(a) # (...KSUID) -> CompressedSet
end
INPUT

    output = <<-'OUTPUT'
func f(a ...KSUID) CompressedSet {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__ksuid_uint32_ksuid_uint128_length_int_count_int_
    assert_equal({params: ["[]KSUID", "uint32", "KSUID", "uint128"], returns: [{name: "length", type: "int"}, {name: "count", type: "int"}]}, parse("# ([]KSUID, uint32, KSUID, uint128) -> (length int, count int)"))

    input = signature(<<-'INPUT')
def f(a, b, c, d) # ([]KSUID, uint32, KSUID, uint128) -> (length int, count int)
end
INPUT

    output = <<-'OUTPUT'
func f(a []KSUID, b uint32, c KSUID, d uint128) (length int, count int) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__byte_uint128_int_byte
    assert_equal({params: ["[]byte", "uint128", "int"], returns: [{name: nil, type: "[]byte"}]}, parse("# ([]byte, uint128, int) -> []byte"))

    input = signature(<<-'INPUT')
def f(a, b, c) # ([]byte, uint128, int) -> []byte
end
INPUT

    output = <<-'OUTPUT'
func f(a []byte, b uint128, c int) []byte {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__byte_uint64_int_byte
    assert_equal({params: ["[]byte", "uint64", "int"], returns: [{name: nil, type: "[]byte"}]}, parse("# ([]byte, uint64, int) -> []byte"))

    input = signature(<<-'INPUT')
def f(a, b, c) # ([]byte, uint64, int) -> []byte
end
INPUT

    output = <<-'OUTPUT'
func f(a []byte, b uint64, c int) []byte {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__byte_uint32_int_byte
    assert_equal({params: ["[]byte", "uint32", "int"], returns: [{name: nil, type: "[]byte"}]}, parse("# ([]byte, uint32, int) -> []byte"))

    input = signature(<<-'INPUT')
def f(a, b, c) # ([]byte, uint32, int) -> []byte
end
INPUT

    output = <<-'OUTPUT'
func f(a []byte, b uint32, c int) []byte {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__byte_uint128
    assert_equal({params: ["[]byte"], returns: [{name: nil, type: "uint128"}]}, parse("# ([]byte) -> uint128"))

    input = signature(<<-'INPUT')
def f(a) # ([]byte) -> uint128
end
INPUT

    output = <<-'OUTPUT'
func f(a []byte) uint128 {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__byte_uint64
    assert_equal({params: ["[]byte"], returns: [{name: nil, type: "uint64"}]}, parse("# ([]byte) -> uint64"))

    input = signature(<<-'INPUT')
def f(a) # ([]byte) -> uint64
end
INPUT

    output = <<-'OUTPUT'
func f(a []byte) uint64 {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__byte_uint32
    assert_equal({params: ["[]byte"], returns: [{name: nil, type: "uint32"}]}, parse("# ([]byte) -> uint32"))

    input = signature(<<-'INPUT')
def f(a) # ([]byte) -> uint32
end
INPUT

    output = <<-'OUTPUT'
func f(a []byte) uint32 {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__uint128_int
    assert_equal({params: ["uint128"], returns: [{name: nil, type: "int"}]}, parse("# (uint128) -> int"))

    input = signature(<<-'INPUT')
def f(a) # (uint128) -> int
end
INPUT

    output = <<-'OUTPUT'
func f(a uint128) int {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__uint64_int
    assert_equal({params: ["uint64"], returns: [{name: nil, type: "int"}]}, parse("# (uint64) -> int"))

    input = signature(<<-'INPUT')
def f(a) # (uint64) -> int
end
INPUT

    output = <<-'OUTPUT'
func f(a uint64) int {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__uint32_int
    assert_equal({params: ["uint32"], returns: [{name: nil, type: "int"}]}, parse("# (uint32) -> int"))

    input = signature(<<-'INPUT')
def f(a) # (uint32) -> int
end
INPUT

    output = <<-'OUTPUT'
func f(a uint32) int {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__ksuid_uint128
    assert_equal({params: ["KSUID"], returns: [{name: nil, type: "uint128"}]}, parse("# (KSUID) -> uint128"))

    input = signature(<<-'INPUT')
def f(a) # (KSUID) -> uint128
end
INPUT

    output = <<-'OUTPUT'
func f(a KSUID) uint128 {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__uint32_out_ksuid_
    assert_equal({params: ["uint32"], returns: [{name: "out", type: "KSUID"}]}, parse("# (uint32) -> (out KSUID)"))

    input = signature(<<-'INPUT')
def f(a) # (uint32) -> (out KSUID)
end
INPUT

    output = <<-'OUTPUT'
func f(a uint32) (out KSUID) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__out_16_byte_
    assert_equal({params: [], returns: [{name: "out", type: "[16]byte"}]}, parse("# () -> (out [16]byte)"))

    input = signature(<<-'INPUT')
def f # () -> (out [16]byte)
end
INPUT

    output = <<-'OUTPUT'
func f() (out [16]byte) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__uint128_uint128_z_uint128_
    assert_equal({params: ["uint128", "uint128"], returns: [{name: "z", type: "uint128"}]}, parse("# (uint128, uint128) -> (z uint128)"))

    input = signature(<<-'INPUT')
def f(a, b) # (uint128, uint128) -> (z uint128)
end
INPUT

    output = <<-'OUTPUT'
func f(a uint128, b uint128) (z uint128) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__uint128_z_uint128_
    assert_equal({params: ["uint128"], returns: [{name: "z", type: "uint128"}]}, parse("# (uint128) -> (z uint128)"))

    input = signature(<<-'INPUT')
def f(a) # (uint128) -> (z uint128)
end
INPUT

    output = <<-'OUTPUT'
func f(a uint128) (z uint128) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__string_string_
    assert_equal({params: [], returns: [{name: nil, type: "string"}, {name: nil, type: "string"}]}, parse("# -> (string, string)"))

    input = signature(<<-'INPUT')
def f # -> (string, string)
end
INPUT

    output = <<-'OUTPUT'
func f() (string, string) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__byte_
    assert_equal({params: ["[]byte"], returns: []}, parse("# ([]byte)"))

    input = signature(<<-'INPUT')
def f(a) # ([]byte)
end
INPUT

    output = <<-'OUTPUT'
func f(a []byte) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__any_
    assert_equal({params: ["any"], returns: []}, parse("# (any)"))

    input = signature(<<-'INPUT')
def f(a) # (any)
end
INPUT

    output = <<-'OUTPUT'
func f(a any) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__context_context_error
    assert_equal({params: ["context.Context"], returns: [{name: nil, type: "error"}]}, parse("# (context.Context) -> error"))

    input = signature(<<-'INPUT')
def f(a) # (context.Context) -> error
end
INPUT

    output = <<-'OUTPUT'
func f(a context.Context) error {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__expvar_keyvalue_
    assert_equal({params: ["expvar.KeyValue"], returns: []}, parse("# (expvar.KeyValue)"))

    input = signature(<<-'INPUT')
def f(a) # (expvar.KeyValue)
end
INPUT

    output = <<-'OUTPUT'
func f(a expvar.KeyValue) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__ast_node_bool
    assert_equal({params: ["ast.Node"], returns: [{name: nil, type: "bool"}]}, parse("# (ast.Node) -> bool"))

    input = signature(<<-'INPUT')
def f(a) # (ast.Node) -> bool
end
INPUT

    output = <<-'OUTPUT'
func f(a ast.Node) bool {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__os_file_error
    assert_equal({params: ["*os.File"], returns: [{name: nil, type: "error"}]}, parse("# (*os.File) -> error"))

    input = signature(<<-'INPUT')
def f(a) # (*os.File) -> error
end
INPUT

    output = <<-'OUTPUT'
func f(a *os.File) error {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__int_image_rgba
    assert_equal({params: ["int"], returns: [{name: nil, type: "*image.RGBA"}]}, parse("# (int) -> *image.RGBA"))

    input = signature(<<-'INPUT')
def f(a) # (int) -> *image.RGBA
end
INPUT

    output = <<-'OUTPUT'
func f(a int) *image.RGBA {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__string_func_os_file_error_
    assert_equal({params: ["string", "func(*os.File) error"], returns: []}, parse("# string, func(*os.File) error -> ()"))

    input = signature(<<-'INPUT')
def f(a, b) # string, func(*os.File) error -> ()
end
INPUT

    output = <<-'OUTPUT'
func f(a string, b func(*os.File) error) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__image_image_byte
    assert_equal({params: ["image.Image"], returns: [{name: nil, type: "[]byte"}]}, parse("# (image.Image) -> []byte"))

    input = signature(<<-'INPUT')
def f(a) # (image.Image) -> []byte
end
INPUT

    output = <<-'OUTPUT'
func f(a image.Image) []byte {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__int_iter_seq_int_
    assert_equal({params: ["int"], returns: [{name: nil, type: "iter.Seq[int]"}]}, parse("# (int) -> iter.Seq[int]"))

    input = signature(<<-'INPUT')
def f(a) # (int) -> iter.Seq[int]
end
INPUT

    output = <<-'OUTPUT'
func f(a int) iter.Seq[int] {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__int_bool
    assert_equal({params: ["int"], returns: [{name: nil, type: "bool"}]}, parse("# (int) -> bool"))

    input = signature(<<-'INPUT')
def f(a) # (int) -> bool
end
INPUT

    output = <<-'OUTPUT'
func f(a int) bool {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__byte_error_
    assert_equal({params: [], returns: [{name: nil, type: "[]byte"}, {name: nil, type: "error"}]}, parse("# -> ([]byte, error)"))

    input = signature(<<-'INPUT')
def f # -> ([]byte, error)
end
INPUT

    output = <<-'OUTPUT'
func f() ([]byte, error) {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__string_bool
    assert_equal({params: ["string"], returns: [{name: nil, type: "bool"}]}, parse("# string -> bool"))

    input = signature(<<-'INPUT')
def f(a) # string -> bool
end
INPUT

    output = <<-'OUTPUT'
func f(a string) bool {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__string_url_url
    assert_equal({params: ["string"], returns: [{name: nil, type: "*url.URL"}]}, parse("# (string) -> *url.URL"))

    input = signature(<<-'INPUT')
def f(a) # (string) -> *url.URL
end
INPUT

    output = <<-'OUTPUT'
func f(a string) *url.URL {
}
OUTPUT

    assert_equal(input, output)
  end

  def test_sig__httptrace_gotconninfo_
    assert_equal({params: ["httptrace.GotConnInfo"], returns: []}, parse("# (httptrace.GotConnInfo)"))

    input = signature(<<-'INPUT')
def f(a) # (httptrace.GotConnInfo)
end
INPUT

    output = <<-'OUTPUT'
func f(a httptrace.GotConnInfo) {
}
OUTPUT

    assert_equal(input, output)
  end
end
