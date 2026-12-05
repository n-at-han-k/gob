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
    "#{shims}/ripper_order.rb",
    "#{lib}/syntax_tree/node.rb",
    "#{lib}/syntax_tree/basic_visitor.rb",
    "#{lib}/syntax_tree/visitor.rb",
    "#{lib}/syntax_tree/parser.rb",
    "#{shims}/syntax_tree_entry.rb",
    "#{lib}/syntax_tree/go.rb",
    "#{lib}/syntax_tree/go/node.rb",
    "#{lib}/syntax_tree/go/nodes.rb",
    "#{lib}/syntax_tree/go/visitor.rb",
    "#{lib}/syntax_tree/go/format.rb",
    "#{lib}/syntax_tree/go/pretty_print_visitor.rb",
    "#{lib}/syntax_tree/go/match_visitor.rb",
    "#{lib}/gob/version.rb",
    "#{lib}/gob/ruby_parser.rb",
    "#{lib}/gob/transpilation/context.rb",
    "#{lib}/gob/transpilation/runner.rb",
    "#{lib}/gob/go/printer.rb",
    "#{shims}/gob_entry.rb"
  ]

  FILES = [
    BUNDLE_FILES,
    Dir[File.join(root, "mruby/mrbgems/mruby-prism/mrblib/**/*.rb")],
    PRISM_FILES.map{ |rel| File.join(prism_root, rel) },
  ].sort

  def scan
    identifiers = FILES.filter_map do |file|
      if File.file?(file)
        node = SyntaxTree.parse(File.read(file))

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

          #nodes.concat(node.child_nodes.compact)
        end
      end
    end.uniq.select { |name| name.match?(/\A[A-Za-z_]/) }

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
