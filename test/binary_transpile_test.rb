# frozen_string_literal: true

require_relative "test_helper"
require "open3"
require "tmpdir"
require "syntax_tree/go"
require "minitest/reporters"
require_relative "support/transpile_reporter"

Minitest::Reporters.use! [Gob::TranspileReporter.new(color: true, location: true)]

class BinaryTranspileTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  GOB = ENV.fetch("GOB_BINARY", File.join(ROOT, "build/gob"))
  DEFAULT_PATHS = [
    File.join(ROOT, "test/cases"),
    File.join(ROOT, "test/syntax")
  ].freeze
  PATHS = ENV.fetch("GOB_BINARY_CASE_PATHS", DEFAULT_PATHS.join("\n")).lines.map(&:strip).reject(&:empty?).freeze

  PAIRS = [].tap do |pairs|
    PATHS.each do |path|
      if File.directory?(path)
        Dir[File.join(path, "**/*.gob")].sort.each do |gob|
          go = gob.sub(/\.gob\z/, ".go")
          pairs << [gob, go] if File.file?(go)
        end
      elsif File.file?(path)
        case File.extname(path)
        when ".gob"
          pairs << [path, path.sub(/\.gob\z/, ".go")]
        when ".go"
          pairs << [path.sub(/\.go\z/, ".gob"), path]
        else
          raise ArgumentError, "Expected a .gob file, .go file, or directory: #{path}"
        end
      else
        raise ArgumentError, "Expected a .gob or .go file, or directory: #{path}"
      end
    end
    pairs.uniq!
  end.freeze

  if PAIRS.empty?
    define_method(:test_no_cases_found) { flunk "No .gob/.go pairs found in #{PATHS.join(", ")}" }
  end

  PAIRS.each_with_index do |(gob, go), index|
    test_name = "test_#{index.to_s.rjust(4, "0")}_#{gob.delete_prefix("#{ROOT}/").tr("/.", "__")}"

    define_method(test_name) do
      skip "build/gob not found (run `rake build` first)" unless File.executable?(GOB)

      stdout, stderr, status = Open3.capture3(GOB, "transpile", gob)
      assert status.success?, "gob transpile failed for #{gob}\n#{stderr}"

      expected_go = File.read(go)
      expected_ast = SyntaxTree::Go.parse(expected_go)
      actual_ast = SyntaxTree::Go.parse(stdout)

      assert(
        expected_ast === actual_ast,
        "Binary transpilation mismatch for #{gob.delete_prefix("#{ROOT}/")}\n--- expected\n#{compact_go(expected_go)}\n--- actual\n#{compact_go(stdout)}\n"
      )
    end
  end

  private

    def compact_go(source)
      source.lines.reject { |line| line.strip.empty? }.join
    end
end
