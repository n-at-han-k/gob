#!/usr/bin/env ruby
# frozen_string_literal: true

require "syntax_tree"
require "set"

def referenced_symbol(node)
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

def referenced_symbols(nodes)
  case nodes
  in []
    []
  in [nil, *rest]
    referenced_symbols(rest)
  in [SyntaxTree::Node => node, *rest]
    [*Array(referenced_symbol(node)), *referenced_symbols(node.child_nodes), *referenced_symbols(rest)]
  in [_, *rest]
    referenced_symbols(rest)
  end
end

def file_symbols(paths)
  case paths
  in []
    []
  in [path, *rest] unless File.file?(path)
    file_symbols(rest)
  in [path, *rest]
    [*referenced_symbols([SyntaxTree.parse(File.read(path))]), *file_symbols(rest)]
  end
end

def shipped_source(paths)
  case paths
  in []
    ""
  in [path, *rest] if path.split("/").include?("test") || path.split("/").include?("bintest")
    shipped_source(rest)
  in [path, *rest]
    "#{File.read(path, mode: "rb")}\n#{shipped_source(rest)}"
  end
end

def gem_evidenced?(dir, identifiers)
  source = shipped_source(Dir[File.join(dir, "**/*.{c,h,rb}")])
  return false if source.empty?

  identifiers.any? { |name| source.include?("\"#{name}\"") || source.include?(":#{name}") }
end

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

  gem_mrblib = Dir[File.join(root, "mruby/mrbgems/mruby-prism/mrblib/**/*.rb")].sort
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
  ].map do |rel|
    File.join(prism_root, rel)
  end

  identifiers = file_symbols(bundle_files + gem_mrblib + prism_files)
    .uniq
    .select { |name| name.match?(/\A[A-Za-z_]/) }

  gems_dir = File.join(mruby_src, "mrbgems")
  gems = Dir.children(gems_dir).select { |name|
    name.start_with?("mruby-") &&
      File.directory?(File.join(gems_dir, name)) &&
      gem_evidenced?(File.join(gems_dir, name), identifiers)
  }.sort

  $stderr.puts "scanned #{bundle_files.size + gem_mrblib.size + prism_files.size} files; located #{gems.size} gems"
  gems
end
