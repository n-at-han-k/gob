#!/usr/bin/env ruby
# frozen_string_literal: true

require "syntax_tree"

module SymbolScanner
  module_function

  PRISM_ROOT  = File.join(prism_lib, "lib", "prism")
  SHIMS       = File.join(root, "mruby", "gob", "shims")
  LIB         = File.join(root, "lib")
  PRISM_FILES = %w[
    polyfill/byteindex.rb
    polyfill/warn.rb
    polyfill/unpack1.rb
    node.rb
    visitor.rb
    node_ext.rb
    parse_result/errors.rb
    parse_result/newlines.rb
    parse_result.rb
    serialize.rb
    dispatcher.rb
    reflection.rb
    compiler.rb
    translation.rb
    translation/ripper.rb
    translation/ripper/lexer.rb
    translation/ripper/shim.rb
  ]

  PRISM_LIB    = ENV.fetch("PRISM_LIB")
  ROOT         = ENV.fetch("SRC")
  MRUBY_SRC    = ENV.fetch("MRUBY_SRC")
  GEMS_DIR     = File.join(MRUBY_SRC, "mrbgems")
  BUNDLE_FILES = [
    "#{SHIMS}/ripper_order.rb",
    "#{SHIMS}/syntax_tree_entry.rb",
    "#{SHIMS}/gob_entry.rb",
    "#{LIB}/syntax_tree/node.rb",
    "#{LIB}/syntax_tree/basic_visitor.rb",
    "#{LIB}/syntax_tree/visitor.rb",
    "#{LIB}/syntax_tree/parser.rb",
    "#{LIB}/syntax_tree/go.rb",
    "#{LIB}/syntax_tree/go/node.rb",
    "#{LIB}/syntax_tree/go/nodes.rb",
    "#{LIB}/syntax_tree/go/visitor.rb",
    "#{LIB}/syntax_tree/go/format.rb",
    "#{LIB}/syntax_tree/go/pretty_print_visitor.rb",
    "#{LIB}/syntax_tree/go/match_visitor.rb",
    "#{LIB}/gob/version.rb",
    "#{LIB}/gob/ruby_parser.rb",
    "#{LIB}/gob/transpilation/context.rb",
    "#{LIB}/gob/transpilation/runner.rb",
    "#{LIB}/gob/go/printer.rb",
  ]

  FILES = [
    BUNDLE_FILES,
    Dir[File.join(root, "mruby/mrbgems/mruby-prism/mrblib/**/*.rb")],
    PRISM_FILES.map{ |rel| File.join(prism_root, rel) },
  ].sort.select {|f| File.file(f) }

  def symbols_for(node)
    if node.is_a?(SyntaxTree::Node)
      case node
      in SyntaxTree::VarRef[value: SyntaxTree::Const[value: name]]
        name
      in SyntaxTree::ConstPathRef[constant: SyntaxTree::Const[value: name]]
        name
      in SyntaxTree::CallNode[message: { value: name }]
        name
      in SyntaxTree::VCall[value: { value: name }]
        name
      in SyntaxTree::Command[message: { value: name }]
        name
      else
        nil
      end
    end

    if name.match?(/\A[A-Za-z_]/)
      [name, symbols_for(node.child_nodes)]
    else
      [symbols_for(node.child_nodes)]
    end
  end

  def scan
    files = FILES.map do |file|
      File.read(file).then do |file|
        SyntaxTree.parse(file).then do |node|
          symbols_for(node).compact
        end
      end
    end

    files = files.uniq

    Dir.children(gems_dir).sort.each do |name|
      if name.start_with?("mruby-") && File.directory?(File.join(gems_dir, name))
        paths = Dir[File.join(gems_dir, name, "**/*.{c,h,rb}")].reject { |path| path.include?("/test/") || path.include?("/bintest/") }
        source = paths.map { |path| File.read(path, mode: "rb") rescue "" }.join("\n")

        unless source.empty?
          if identifiers.any? { |identifier| source.include?("\"#{identifier}\"") || source.include?(":#{identifier}") }
            gems << name
          end
        end
      end
    end
  end
end
