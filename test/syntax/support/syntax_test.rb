# frozen_string_literal: true

$LOAD_PATH.unshift(File.expand_path("../../../lib", __dir__))

require "gob"
require "go_formatter"
require "syntax_tree"
require "syntax_tree/go"
require "minitest/autorun"
require "minitest/reporters"
require_relative "syntax_reporter"

Minitest::Reporters.use! [Gob::SyntaxReporter.new(color: true, location: true)]

class SyntaxTest < Minitest::Test
  # Mirrors the CLI: transpile, then gofmt. The tests assert what actually
  # lands on disk, so the expected Go reads as canonical Go rather than as
  # the emitter's unformatted intermediate.
  # ---
  def transpile(src)
    @last_source = src
    @last_ruby_ast = SyntaxTree.parse(src)
    go = Gob.transpile_to_go(src, path: "test.gob", check: false)

    # A few cases transpile a bare statement, which is not a parseable Go
    # file on its own, so there is nothing for gofmt to format.
    # ---
    begin
      GoFormatter.format(go)
    rescue GoFormatter::Error
      go
    end
  end

  # The syntax tests assert the whole emitted file, so a failure is a
  # transpilation mismatch and gets the diffing reporter rather than
  # minitest's default inspect output.
  # ---
  def assert_equal(expected, actual, msg = nil)
    super
  rescue Minitest::Assertion => e
    raise e unless @last_source && actual.is_a?(String) && expected.is_a?(String)

    raise mismatch(emitted: actual, expected: expected)
  end

  def assert_includes(collection, obj, msg = nil)
    super
  rescue Minitest::Assertion => e
    raise e unless @last_source && collection.is_a?(String) && obj.is_a?(String)

    raise mismatch(emitted: collection, expected: obj)
  end

  private

  def mismatch(emitted:, expected:)
    emitted_ast = begin
      SyntaxTree::Go.parse(emitted)
    rescue
      nil
    end

    expected_ast = begin
      SyntaxTree::Go.parse(expected)
    rescue
      expected
    end

    Gob::SyntaxMismatch.new(
      source: @last_source,
      ruby_ast: @last_ruby_ast,
      expected: expected,
      expected_ast: expected_ast,
      emitted: emitted,
      emitted_ast: emitted_ast
    )
  end
end
