# frozen_string_literal: true

require_relative "test_helper"
require "open3"
require_relative "syntax/support/syntax_test"

module BinarySyntaxOverride
  GOB = ENV.fetch("GOB_BINARY", File.expand_path("../build/gob", __dir__))

  def setup
    skip "build/gob not found (run `rake build` first)" unless File.executable?(GOB)
    super
  end

  def transpile(src)
    @last_source = src
    @last_ruby_ast = SyntaxTree.parse(src)
    stdout, stderr, status = Open3.capture3(GOB, "transpile", "-", stdin_data: src)
    raise "gob transpile failed\n#{stderr}" unless status.success?

    stdout
  end
end

SyntaxTest.prepend(BinarySyntaxOverride)

Dir[File.join(__dir__, "syntax", "*_test.rb")].sort.each { |f| require_relative f }
