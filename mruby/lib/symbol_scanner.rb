#!/usr/bin/env ruby
# frozen_string_literal: true

require "syntax_tree"

def scan_mruby_gems
  prism_lib = ENV.fetch("PRISM_LIB")
  root = ENV.fetch("SRC")
  mruby_src = ENV.fetch("MRUBY_SRC")

  shims = File.join(root, "mruby", "gob", "shims")
  lib = File.join(root, "lib")

  bundle_files = [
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

  prism_root = File.join(prism_lib, "lib", "prism")
  prism_files = %w[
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

  files = bundle_files + Dir[File.join(root, "mruby/mrbgems/mruby-prism/mrblib/**/*.rb")].sort
  prism_files.each { |rel| files << File.join(prism_root, rel) }

  nodes = []
  files.each do |file|
    if File.file?(file)
      nodes << SyntaxTree.parse(File.read(file))
    end
  end

  identifiers = []
  until nodes.empty?
    node = nodes.shift
    unless node.is_a?(SyntaxTree::Node)
      next
    end

    case node
    in SyntaxTree::VarRef[value: SyntaxTree::Const[value: name]]
      identifiers << name
    in SyntaxTree::ConstPathRef[constant: SyntaxTree::Const[value: name]]
      identifiers << name
    in SyntaxTree::CallNode[message: { value: name }]
      identifiers << name
    in SyntaxTree::VCall[value: { value: name }]
      identifiers << name
    in SyntaxTree::Command[message: { value: name }]
      identifiers << name
    else
    end

    nodes.concat(node.child_nodes.compact)
  end

  identifiers = identifiers.uniq.select { |name| name.match?(/\A[A-Za-z_]/) }

  gems_dir = File.join(mruby_src, "mrbgems")
  gems = []

  Dir.children(gems_dir).sort.each do |name|
    unless name.start_with?("mruby-") && File.directory?(File.join(gems_dir, name))
      next
    end

    paths = Dir[File.join(gems_dir, name, "**/*.{c,h,rb}")].reject { |path| path.include?("/test/") || path.include?("/bintest/") }
    source = paths.map { |path| File.read(path, mode: "rb") rescue "" }.join("\n")
    if source.empty?
      next
    end

    if identifiers.any? { |identifier| source.include?("\"#{identifier}\"") || source.include?(":#{identifier}") }
      gems << name
    end
  end

  $stderr.puts "scanned #{files.count { |file| File.file?(file) }} files; located #{gems.size} gems"
  gems
end
