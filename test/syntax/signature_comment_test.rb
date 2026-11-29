# frozen_string_literal: true

require_relative "support/syntax_test"
require "gob/transpilation/runner"

class SignatureCommentTest < SyntaxTest
  def parse(text)
    obj = Object.new
    obj.extend(Gob::Transpilation::Runner::DefinitionNodes)
    obj.parse_signature_comment(text)
  end

  # The comment under test comes first, then the params and returns it is
  # expected to parse into, one per line.
  # ---
  def assert_signature(comment, params:, returns:)
    assert_equal({ params: params, returns: returns }, parse(comment))
  end

  # The Go function signature a gob definition transpiles into: the opening
  # line and the closing brace.
  # ---
  def signature(definition)
    go = transpile("module Main\n  #{definition}\n  end\nend\n")
    go[/^func [^\n]*\n\}\n/]
  end

  def test_empty_signature
    assert_signature "# ",
      params: [],
      returns: []

    assert_equal(<<-'GO', signature("def f # "))
func f() {
}
    GO
  end

  def test_no_params_no_return
    assert_signature "# ()",
      params: [],
      returns: []

    assert_equal(<<-'GO', signature("def f # ()"))
func f() {
}
    GO
  end

  def test_params_only_outer_parens
    assert_signature "# (int, string)",
      params: ["int", "string"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a, b) # (int, string)"))
func f(a int, b string) {
}
    GO
  end

  def test_single_return
    assert_signature "# (int, int) -> int",
      params: ["int", "int"],
      returns: [{ name: nil, type: "int" }]

    assert_equal(<<-'GO', signature("def f(a, b) # (int, int) -> int"))
func f(a int, b int) int {
}
    GO
  end

  def test_multiple_returns
    assert_signature "# ([]byte) -> (int, error)",
      params: ["[]byte"],
      returns: [{ name: nil, type: "int" }, { name: nil, type: "error" }]

    assert_equal(<<-'GO', signature("def f(a) # ([]byte) -> (int, error)"))
func f(a []byte) (int, error) {
}
    GO
  end

  def test_named_return
    assert_signature "# (string) -> (n int, err error)",
      params: ["string"],
      returns: [{ name: "n", type: "int" }, { name: "err", type: "error" }]

    assert_equal(<<-'GO', signature("def f(a) # (string) -> (n int, err error)"))
func f(a string) (n int, err error) {
}
    GO
  end

  def test_void_return_arrow_empty_parens
    assert_signature "# (int) -> ()",
      params: ["int"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (int) -> ()"))
func f(a int) {
}
    GO
  end

  def test_func_typed_param_with_return
    assert_signature "# func(Event) -> error",
      params: ["func(Event)"],
      returns: [{ name: nil, type: "error" }]

    assert_equal(<<-'GO', signature("def f(a) # func(Event) -> error"))
func f(a func(Event)) error {
}
    GO
  end

  def test_func_typed_param_void
    assert_signature "# context.Context, string, func(directory.Event) -> ()",
      params: ["context.Context", "string", "func(directory.Event)"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a, b, c) # context.Context, string, func(directory.Event) -> ()"))
func f(a context.Context, b string, c func(directory.Event)) {
}
    GO
  end

  def test_func_param_with_multiple_args
    assert_signature "# func(int, string) bool -> ()",
      params: ["func(int, string) bool"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # func(int, string) bool -> ()"))
func f(a func(int, string) bool) {
}
    GO
  end

  # A comma inside a nested type must not be read as a parameter separator.
  # The outer-parens form used to split `func(string, webdav.FileInfo)` into
  # `func(string` and `webdav.FileInfo)`, emitting Go with an unmatched paren.
  def test_func_param_with_multiple_args_inside_outer_parens
    assert_signature "# (context.Context, string, func(string, webdav.FileInfo)) -> error",
      params: ["context.Context", "string", "func(string, webdav.FileInfo)"],
      returns: [{ name: nil, type: "error" }]

    assert_equal(<<-'GO', signature("def f(a, b, c) # (context.Context, string, func(string, webdav.FileInfo)) -> error"))
func f(a context.Context, b string, c func(string, webdav.FileInfo)) error {
}
    GO
  end

  def test_func_param_with_multiple_args_not_last_inside_outer_parens
    assert_signature "# (func(int, string), error) -> error",
      params: ["func(int, string)", "error"],
      returns: [{ name: nil, type: "error" }]

    assert_equal(<<-'GO', signature("def f(a, b) # (func(int, string), error) -> error"))
func f(a func(int, string), b error) error {
}
    GO
  end

  def test_nested_func_param_inside_outer_parens
    assert_signature "# (func(func(int, int) int)) -> error",
      params: ["func(func(int, int) int)"],
      returns: [{ name: nil, type: "error" }]

    assert_equal(<<-'GO', signature("def f(a) # (func(func(int, int) int)) -> error"))
func f(a func(func(int, int) int)) error {
}
    GO
  end

  def test_generic_brackets_with_multiple_type_args_param
    assert_signature "# (iter.Seq2[int, string]) -> error",
      params: ["iter.Seq2[int, string]"],
      returns: [{ name: nil, type: "error" }]

    assert_equal(<<-'GO', signature("def f(a) # (iter.Seq2[int, string]) -> error"))
func f(a iter.Seq2[int, string]) error {
}
    GO
  end

  def test_generic_brackets_with_multiple_type_args_return
    assert_signature "# () -> (iter.Seq2[string, int], error)",
      params: [],
      returns: [{ name: nil, type: "iter.Seq2[string, int]" }, { name: nil, type: "error" }]

    assert_equal(<<-'GO', signature("def f # () -> (iter.Seq2[string, int], error)"))
func f() (iter.Seq2[string, int], error) {
}
    GO
  end

  def test_map_param_with_func_value_containing_comma
    assert_signature "# (map[string]func(int, int)) -> error",
      params: ["map[string]func(int, int)"],
      returns: [{ name: nil, type: "error" }]

    assert_equal(<<-'GO', signature("def f(a) # (map[string]func(int, int)) -> error"))
func f(a map[string]func(int, int)) error {
}
    GO
  end

  def test_variadic_param
    assert_signature "# ([]byte, ...KSUID) -> CompressedSet",
      params: ["[]byte", "...KSUID"],
      returns: [{ name: nil, type: "CompressedSet" }]

    assert_equal(<<-'GO', signature("def f(a, b) # ([]byte, ...KSUID) -> CompressedSet"))
func f(a []byte, b ...KSUID) CompressedSet {
}
    GO
  end

  def test_pointer_and_slice_types
    assert_signature "# (*http.Request, error) -> (*http.Request, interface{})",
      params: ["*http.Request", "error"],
      returns: [{ name: nil, type: "*http.Request" }, { name: nil, type: "interface{}" }]

    assert_equal(<<-'GO', signature("def f(a, b) # (*http.Request, error) -> (*http.Request, interface{})"))
func f(a *http.Request, b error) (*http.Request, interface{}) {
}
    GO
  end

  def test_generic_brackets
    assert_signature "# () -> iter.Seq[int]",
      params: [],
      returns: [{ name: nil, type: "iter.Seq[int]" }]

    assert_equal(<<-'GO', signature("def f # () -> iter.Seq[int]"))
func f() iter.Seq[int] {
}
    GO
  end

  def test_no_outer_parens_form
    assert_signature "# int, int -> int",
      params: ["int", "int"],
      returns: [{ name: nil, type: "int" }]

    assert_equal(<<-'GO', signature("def f(a, b) # int, int -> int"))
func f(a int, b int) int {
}
    GO
  end

  def test_sig__chi_router_string_http_filesystem_
    assert_signature "# (chi.Router, string, http.FileSystem)",
      params: ["chi.Router", "string", "http.FileSystem"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a, b, c) # (chi.Router, string, http.FileSystem)"))
func f(a chi.Router, b string, c http.FileSystem) {
}
    GO
  end

  def test_sig__http_handler
    assert_signature "# -> http.Handler",
      params: [],
      returns: [{name: nil, type: "http.Handler"}]

    assert_equal(<<-'GO', signature("def f # -> http.Handler"))
func f() http.Handler {
}
    GO
  end

  def test_sig__chi_router_
    assert_signature "# (chi.Router)",
      params: ["chi.Router"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (chi.Router)"))
func f(a chi.Router) {
}
    GO
  end

  def test_sig__string_string_http_handler_error
    assert_signature "# (string, string, http.Handler) -> error",
      params: ["string", "string", "http.Handler"],
      returns: [{name: nil, type: "error"}]

    assert_equal(<<-'GO', signature("def f(a, b, c) # (string, string, http.Handler) -> error"))
func f(a string, b string, c http.Handler) error {
}
    GO
  end

  def test_sig__chi_router
    assert_signature "# -> chi.Router",
      params: [],
      returns: [{name: nil, type: "chi.Router"}]

    assert_equal(<<-'GO', signature("def f # -> chi.Router"))
func f() chi.Router {
}
    GO
  end

  def test_sig__string_func_http_handler_http_handler
    assert_signature "# (string) -> func(http.Handler) http.Handler",
      params: ["string"],
      returns: [{name: nil, type: "func(http.Handler) http.Handler"}]

    assert_equal(<<-'GO', signature("def f(a) # (string) -> func(http.Handler) http.Handler"))
func f(a string) func(http.Handler) http.Handler {
}
    GO
  end

  def test_sig__http_handler_http_handler
    assert_signature "# (http.Handler) -> http.Handler",
      params: ["http.Handler"],
      returns: [{name: nil, type: "http.Handler"}]

    assert_equal(<<-'GO', signature("def f(a) # (http.Handler) -> http.Handler"))
func f(a http.Handler) http.Handler {
}
    GO
  end

  def test_sig__data_article_article
    assert_signature "# (*data.Article) -> *Article",
      params: ["*data.Article"],
      returns: [{name: nil, type: "*Article"}]

    assert_equal(<<-'GO', signature("def f(a) # (*data.Article) -> *Article"))
func f(a *data.Article) *Article {
}
    GO
  end

  def test_sig__chan_bool_
    assert_signature "# (chan bool)",
      params: ["chan bool"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (chan bool)"))
func f(a chan bool) {
}
    GO
  end

  def test_sig__func_int
    assert_signature "# -> func() int",
      params: [],
      returns: [{name: nil, type: "func() int"}]

    assert_equal(<<-'GO', signature("def f # -> func() int"))
func f() func() int {
}
    GO
  end

  def test_sig__string_os_file
    assert_signature "# (string) -> *os.File",
      params: ["string"],
      returns: [{name: nil, type: "*os.File"}]

    assert_equal(<<-'GO', signature("def f(a) # (string) -> *os.File"))
func f(a string) *os.File {
}
    GO
  end

  def test_sig__os_file_
    assert_signature "# (*os.File)",
      params: ["*os.File"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (*os.File)"))
func f(a *os.File) {
}
    GO
  end

  def test_sig__error_
    assert_signature "# (error)",
      params: ["error"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (error)"))
func f(a error) {
}
    GO
  end

  def test_sig__string_
    assert_signature "# (string)",
      params: ["string"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (string)"))
func f(a string) {
}
    GO
  end

  def test_sig__string_fs_direntry_error_error
    assert_signature "# (string, fs.DirEntry, error) -> error",
      params: ["string", "fs.DirEntry", "error"],
      returns: [{name: nil, type: "error"}]

    assert_equal(<<-'GO', signature("def f(a, b, c) # (string, fs.DirEntry, error) -> error"))
func f(a string, b fs.DirEntry, c error) error {
}
    GO
  end

  def test_sig__int_error
    assert_signature "# (int) -> error",
      params: ["int"],
      returns: [{name: nil, type: "error"}]

    assert_equal(<<-'GO', signature("def f(a) # (int) -> error"))
func f(a int) error {
}
    GO
  end

  def test_sig__int_int_int_int
    assert_signature "# (int, int, int) -> int",
      params: ["int", "int", "int"],
      returns: [{name: nil, type: "int"}]

    assert_equal(<<-'GO', signature("def f(a, b, c) # (int, int, int) -> int"))
func f(a int, b int, c int) int {
}
    GO
  end

  def test_sig__int
    assert_signature "# -> int",
      params: [],
      returns: [{name: nil, type: "int"}]

    assert_equal(<<-'GO', signature("def f # -> int"))
func f() int {
}
    GO
  end

  def test_sig__int_int_
    assert_signature "# -> (int, int)",
      params: [],
      returns: [{name: nil, type: "int"}, {name: nil, type: "int"}]

    assert_equal(<<-'GO', signature("def f # -> (int, int)"))
func f() (int, int) {
}
    GO
  end

  def test_sig__int_
    assert_signature "# (int)",
      params: ["int"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (int)"))
func f(a int) {
}
    GO
  end

  def test_sig__int_
    assert_signature "# (*int)",
      params: ["*int"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (*int)"))
func f(a *int) {
}
    GO
  end

  def test_sig__rune_
    assert_signature "# (rune)",
      params: ["rune"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (rune)"))
func f(a rune) {
}
    GO
  end

  def test_sig__string_person
    assert_signature "# (string) -> *person",
      params: ["string"],
      returns: [{name: nil, type: "*person"}]

    assert_equal(<<-'GO', signature("def f(a) # (string) -> *person"))
func f(a string) *person {
}
    GO
  end

  def test_sig__net_conn_
    assert_signature "# (net.Conn)",
      params: ["net.Conn"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (net.Conn)"))
func f(a net.Conn) {
}
    GO
  end

  def test_sig__int_chan_int_chan_int_
    assert_signature "# (int, <-chan int, chan<- int)",
      params: ["int", "<-chan int", "chan<- int"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a, b, c) # (int, <-chan int, chan<- int)"))
func f(a int, b <-chan int, c chan<- int) {
}
    GO
  end

  def test_sig__byte_byte
    assert_signature "# (byte) -> byte",
      params: ["byte"],
      returns: [{name: nil, type: "byte"}]

    assert_equal(<<-'GO', signature("def f(a) # (byte) -> byte"))
func f(a byte) byte {
}
    GO
  end

  def test_sig__ksuid_ksuid_
    assert_signature "# (ksuid.KSUID)",
      params: ["ksuid.KSUID"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (ksuid.KSUID)"))
func f(a ksuid.KSUID) {
}
    GO
  end

  def test_sig__byte_byte
    assert_signature "# ([]byte) -> []byte",
      params: ["[]byte"],
      returns: [{name: nil, type: "[]byte"}]

    assert_equal(<<-'GO', signature("def f(a) # ([]byte) -> []byte"))
func f(a []byte) []byte {
}
    GO
  end

  def test_sig__string_error
    assert_signature "# (string) -> error",
      params: ["string"],
      returns: [{name: nil, type: "error"}]

    assert_equal(<<-'GO', signature("def f(a) # (string) -> error"))
func f(a string) error {
}
    GO
  end

  def test_sig__byte_error_
    assert_signature "# () -> ([]byte, error)",
      params: [],
      returns: [{name: nil, type: "[]byte"}, {name: nil, type: "error"}]

    assert_equal(<<-'GO', signature("def f # () -> ([]byte, error)"))
func f() ([]byte, error) {
}
    GO
  end

  def test_sig__byte_error
    assert_signature "# ([]byte) -> error",
      params: ["[]byte"],
      returns: [{name: nil, type: "error"}]

    assert_equal(<<-'GO', signature("def f(a) # ([]byte) -> error"))
func f(a []byte) error {
}
    GO
  end

  def test_sig__driver_value_error_
    assert_signature "# () -> (driver.Value, error)",
      params: [],
      returns: [{name: nil, type: "driver.Value"}, {name: nil, type: "error"}]

    assert_equal(<<-'GO', signature("def f # () -> (driver.Value, error)"))
func f() (driver.Value, error) {
}
    GO
  end

  def test_sig__interface_error
    assert_signature "# (interface{}) -> error",
      params: ["interface{}"],
      returns: [{name: nil, type: "error"}]

    assert_equal(<<-'GO', signature("def f(a) # (interface{}) -> error"))
func f(a interface{}) error {
}
    GO
  end

  def test_sig__string_ksuid
    assert_signature "# (string) -> KSUID",
      params: ["string"],
      returns: [{name: nil, type: "KSUID"}]

    assert_equal(<<-'GO', signature("def f(a) # (string) -> KSUID"))
func f(a string) KSUID {
}
    GO
  end

  def test_sig__time_time_uint32
    assert_signature "# (time.Time) -> uint32",
      params: ["time.Time"],
      returns: [{name: nil, type: "uint32"}]

    assert_equal(<<-'GO', signature("def f(a) # (time.Time) -> uint32"))
func f(a time.Time) uint32 {
}
    GO
  end

  def test_sig__uint32_time_time
    assert_signature "# (uint32) -> time.Time",
      params: ["uint32"],
      returns: [{name: nil, type: "time.Time"}]

    assert_equal(<<-'GO', signature("def f(a) # (uint32) -> time.Time"))
func f(a uint32) time.Time {
}
    GO
  end

  def test_sig__ksuid_ksuid_err_error_
    assert_signature "# () -> (ksuid KSUID, err error)",
      params: [],
      returns: [{name: "ksuid", type: "KSUID"}, {name: "err", type: "error"}]

    assert_equal(<<-'GO', signature("def f # () -> (ksuid KSUID, err error)"))
func f() (ksuid KSUID, err error) {
}
    GO
  end

  def test_sig__byte_ksuid
    assert_signature "# ([]byte) -> KSUID",
      params: ["[]byte"],
      returns: [{name: nil, type: "KSUID"}]

    assert_equal(<<-'GO', signature("def f(a) # ([]byte) -> KSUID"))
func f(a []byte) KSUID {
}
    GO
  end

  def test_sig__io_reader_
    assert_signature "# (io.Reader)",
      params: ["io.Reader"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (io.Reader)"))
func f(a io.Reader) {
}
    GO
  end

  def test_sig__ksuid_
    assert_signature "# ([]KSUID)",
      params: ["[]KSUID"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # ([]KSUID)"))
func f(a []KSUID) {
}
    GO
  end

  def test_sig__ksuid_bool
    assert_signature "# ([]KSUID) -> bool",
      params: ["[]KSUID"],
      returns: [{name: nil, type: "bool"}]

    assert_equal(<<-'GO', signature("def f(a) # ([]KSUID) -> bool"))
func f(a []KSUID) bool {
}
    GO
  end

  def test_sig__ksuid_int_int_
    assert_signature "# ([]KSUID, int, int)",
      params: ["[]KSUID", "int", "int"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a, b, c) # ([]KSUID, int, int)"))
func f(a []KSUID, b int, c int) {
}
    GO
  end

  def test_sig__r_io_reader_err_error_
    assert_signature "# () -> (r io.Reader, err error)",
      params: [],
      returns: [{name: "r", type: "io.Reader"}, {name: "err", type: "error"}]

    assert_equal(<<-'GO', signature("def f # () -> (r io.Reader, err error)"))
func f() (r io.Reader, err error) {
}
    GO
  end

  def test_sig__seed_int64_err_error_
    assert_signature "# () -> (seed int64, err error)",
      params: [],
      returns: [{name: "seed", type: "int64"}, {name: "err", type: "error"}]

    assert_equal(<<-'GO', signature("def f # () -> (seed int64, err error)"))
func f() (seed int64, err error) {
}
    GO
  end

  def test_sig__ksuid_error_
    assert_signature "# () -> (KSUID, error)",
      params: [],
      returns: [{name: nil, type: "KSUID"}, {name: nil, type: "error"}]

    assert_equal(<<-'GO', signature("def f # () -> (KSUID, error)"))
func f() (KSUID, error) {
}
    GO
  end

  def test_sig__min_ksuid_max_ksuid_
    assert_signature "# () -> (min KSUID, max KSUID)",
      params: [],
      returns: [{name: "min", type: "KSUID"}, {name: "max", type: "KSUID"}]

    assert_equal(<<-'GO', signature("def f # () -> (min KSUID, max KSUID)"))
func f() (min KSUID, max KSUID) {
}
    GO
  end

  def test_sig__bytes_buffer_
    assert_signature "# (*bytes.Buffer)",
      params: ["*bytes.Buffer"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (*bytes.Buffer)"))
func f(a *bytes.Buffer) {
}
    GO
  end

  def test_sig__ksuid_compressedset
    assert_signature "# (...KSUID) -> CompressedSet",
      params: ["...KSUID"],
      returns: [{name: nil, type: "CompressedSet"}]

    assert_equal(<<-'GO', signature("def f(a) # (...KSUID) -> CompressedSet"))
func f(a ...KSUID) CompressedSet {
}
    GO
  end

  def test_sig__ksuid_uint32_ksuid_uint128_length_int_count_int_
    assert_signature "# ([]KSUID, uint32, KSUID, uint128) -> (length int, count int)",
      params: ["[]KSUID", "uint32", "KSUID", "uint128"],
      returns: [{name: "length", type: "int"}, {name: "count", type: "int"}]

    assert_equal(<<-'GO', signature("def f(a, b, c, d) # ([]KSUID, uint32, KSUID, uint128) -> (length int, count int)"))
func f(a []KSUID, b uint32, c KSUID, d uint128) (length int, count int) {
}
    GO
  end

  def test_sig__byte_uint128_int_byte
    assert_signature "# ([]byte, uint128, int) -> []byte",
      params: ["[]byte", "uint128", "int"],
      returns: [{name: nil, type: "[]byte"}]

    assert_equal(<<-'GO', signature("def f(a, b, c) # ([]byte, uint128, int) -> []byte"))
func f(a []byte, b uint128, c int) []byte {
}
    GO
  end

  def test_sig__byte_uint64_int_byte
    assert_signature "# ([]byte, uint64, int) -> []byte",
      params: ["[]byte", "uint64", "int"],
      returns: [{name: nil, type: "[]byte"}]

    assert_equal(<<-'GO', signature("def f(a, b, c) # ([]byte, uint64, int) -> []byte"))
func f(a []byte, b uint64, c int) []byte {
}
    GO
  end

  def test_sig__byte_uint32_int_byte
    assert_signature "# ([]byte, uint32, int) -> []byte",
      params: ["[]byte", "uint32", "int"],
      returns: [{name: nil, type: "[]byte"}]

    assert_equal(<<-'GO', signature("def f(a, b, c) # ([]byte, uint32, int) -> []byte"))
func f(a []byte, b uint32, c int) []byte {
}
    GO
  end

  def test_sig__byte_uint128
    assert_signature "# ([]byte) -> uint128",
      params: ["[]byte"],
      returns: [{name: nil, type: "uint128"}]

    assert_equal(<<-'GO', signature("def f(a) # ([]byte) -> uint128"))
func f(a []byte) uint128 {
}
    GO
  end

  def test_sig__byte_uint64
    assert_signature "# ([]byte) -> uint64",
      params: ["[]byte"],
      returns: [{name: nil, type: "uint64"}]

    assert_equal(<<-'GO', signature("def f(a) # ([]byte) -> uint64"))
func f(a []byte) uint64 {
}
    GO
  end

  def test_sig__byte_uint32
    assert_signature "# ([]byte) -> uint32",
      params: ["[]byte"],
      returns: [{name: nil, type: "uint32"}]

    assert_equal(<<-'GO', signature("def f(a) # ([]byte) -> uint32"))
func f(a []byte) uint32 {
}
    GO
  end

  def test_sig__uint128_int
    assert_signature "# (uint128) -> int",
      params: ["uint128"],
      returns: [{name: nil, type: "int"}]

    assert_equal(<<-'GO', signature("def f(a) # (uint128) -> int"))
func f(a uint128) int {
}
    GO
  end

  def test_sig__uint64_int
    assert_signature "# (uint64) -> int",
      params: ["uint64"],
      returns: [{name: nil, type: "int"}]

    assert_equal(<<-'GO', signature("def f(a) # (uint64) -> int"))
func f(a uint64) int {
}
    GO
  end

  def test_sig__uint32_int
    assert_signature "# (uint32) -> int",
      params: ["uint32"],
      returns: [{name: nil, type: "int"}]

    assert_equal(<<-'GO', signature("def f(a) # (uint32) -> int"))
func f(a uint32) int {
}
    GO
  end

  def test_sig__ksuid_uint128
    assert_signature "# (KSUID) -> uint128",
      params: ["KSUID"],
      returns: [{name: nil, type: "uint128"}]

    assert_equal(<<-'GO', signature("def f(a) # (KSUID) -> uint128"))
func f(a KSUID) uint128 {
}
    GO
  end

  def test_sig__uint32_out_ksuid_
    assert_signature "# (uint32) -> (out KSUID)",
      params: ["uint32"],
      returns: [{name: "out", type: "KSUID"}]

    assert_equal(<<-'GO', signature("def f(a) # (uint32) -> (out KSUID)"))
func f(a uint32) (out KSUID) {
}
    GO
  end

  def test_sig__out_16_byte_
    assert_signature "# () -> (out [16]byte)",
      params: [],
      returns: [{name: "out", type: "[16]byte"}]

    assert_equal(<<-'GO', signature("def f # () -> (out [16]byte)"))
func f() (out [16]byte) {
}
    GO
  end

  def test_sig__uint128_uint128_z_uint128_
    assert_signature "# (uint128, uint128) -> (z uint128)",
      params: ["uint128", "uint128"],
      returns: [{name: "z", type: "uint128"}]

    assert_equal(<<-'GO', signature("def f(a, b) # (uint128, uint128) -> (z uint128)"))
func f(a uint128, b uint128) (z uint128) {
}
    GO
  end

  def test_sig__uint128_z_uint128_
    assert_signature "# (uint128) -> (z uint128)",
      params: ["uint128"],
      returns: [{name: "z", type: "uint128"}]

    assert_equal(<<-'GO', signature("def f(a) # (uint128) -> (z uint128)"))
func f(a uint128) (z uint128) {
}
    GO
  end

  def test_sig__string_string_
    assert_signature "# -> (string, string)",
      params: [],
      returns: [{name: nil, type: "string"}, {name: nil, type: "string"}]

    assert_equal(<<-'GO', signature("def f # -> (string, string)"))
func f() (string, string) {
}
    GO
  end

  def test_sig__byte_
    assert_signature "# ([]byte)",
      params: ["[]byte"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # ([]byte)"))
func f(a []byte) {
}
    GO
  end

  def test_sig__any_
    assert_signature "# (any)",
      params: ["any"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (any)"))
func f(a any) {
}
    GO
  end

  def test_sig__context_context_error
    assert_signature "# (context.Context) -> error",
      params: ["context.Context"],
      returns: [{name: nil, type: "error"}]

    assert_equal(<<-'GO', signature("def f(a) # (context.Context) -> error"))
func f(a context.Context) error {
}
    GO
  end

  def test_sig__expvar_keyvalue_
    assert_signature "# (expvar.KeyValue)",
      params: ["expvar.KeyValue"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (expvar.KeyValue)"))
func f(a expvar.KeyValue) {
}
    GO
  end

  def test_sig__ast_node_bool
    assert_signature "# (ast.Node) -> bool",
      params: ["ast.Node"],
      returns: [{name: nil, type: "bool"}]

    assert_equal(<<-'GO', signature("def f(a) # (ast.Node) -> bool"))
func f(a ast.Node) bool {
}
    GO
  end

  def test_sig__os_file_error
    assert_signature "# (*os.File) -> error",
      params: ["*os.File"],
      returns: [{name: nil, type: "error"}]

    assert_equal(<<-'GO', signature("def f(a) # (*os.File) -> error"))
func f(a *os.File) error {
}
    GO
  end

  def test_sig__int_image_rgba
    assert_signature "# (int) -> *image.RGBA",
      params: ["int"],
      returns: [{name: nil, type: "*image.RGBA"}]

    assert_equal(<<-'GO', signature("def f(a) # (int) -> *image.RGBA"))
func f(a int) *image.RGBA {
}
    GO
  end

  def test_sig__string_func_os_file_error_
    assert_signature "# string, func(*os.File) error -> ()",
      params: ["string", "func(*os.File) error"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a, b) # string, func(*os.File) error -> ()"))
func f(a string, b func(*os.File) error) {
}
    GO
  end

  def test_sig__image_image_byte
    assert_signature "# (image.Image) -> []byte",
      params: ["image.Image"],
      returns: [{name: nil, type: "[]byte"}]

    assert_equal(<<-'GO', signature("def f(a) # (image.Image) -> []byte"))
func f(a image.Image) []byte {
}
    GO
  end

  def test_sig__int_iter_seq_int_
    assert_signature "# (int) -> iter.Seq[int]",
      params: ["int"],
      returns: [{name: nil, type: "iter.Seq[int]"}]

    assert_equal(<<-'GO', signature("def f(a) # (int) -> iter.Seq[int]"))
func f(a int) iter.Seq[int] {
}
    GO
  end

  def test_sig__int_bool
    assert_signature "# (int) -> bool",
      params: ["int"],
      returns: [{name: nil, type: "bool"}]

    assert_equal(<<-'GO', signature("def f(a) # (int) -> bool"))
func f(a int) bool {
}
    GO
  end

  def test_sig__byte_error_
    assert_signature "# -> ([]byte, error)",
      params: [],
      returns: [{name: nil, type: "[]byte"}, {name: nil, type: "error"}]

    assert_equal(<<-'GO', signature("def f # -> ([]byte, error)"))
func f() ([]byte, error) {
}
    GO
  end

  def test_sig__string_bool
    assert_signature "# string -> bool",
      params: ["string"],
      returns: [{name: nil, type: "bool"}]

    assert_equal(<<-'GO', signature("def f(a) # string -> bool"))
func f(a string) bool {
}
    GO
  end

  def test_sig__string_url_url
    assert_signature "# (string) -> *url.URL",
      params: ["string"],
      returns: [{name: nil, type: "*url.URL"}]

    assert_equal(<<-'GO', signature("def f(a) # (string) -> *url.URL"))
func f(a string) *url.URL {
}
    GO
  end

  def test_sig__httptrace_gotconninfo_
    assert_signature "# (httptrace.GotConnInfo)",
      params: ["httptrace.GotConnInfo"],
      returns: []

    assert_equal(<<-'GO', signature("def f(a) # (httptrace.GotConnInfo)"))
func f(a httptrace.GotConnInfo) {
}
    GO
  end
end
