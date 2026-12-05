#!/usr/bin/env ruby
# frozen_string_literal: true

# Scans the Ruby source that runs inside the embedded mruby VM and
# locates the mruby gems that provide the symbols it uses.
require "prism"
require "set"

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
    polyfill/byteindex.rb polyfill/warn.rb polyfill/unpack1.rb
    node.rb visitor.rb node_ext.rb
    parse_result/errors.rb parse_result/newlines.rb parse_result.rb
    serialize.rb dispatcher.rb reflection.rb compiler.rb translation.rb
    translation/ripper.rb translation/ripper/lexer.rb translation/ripper/shim.rb
  ].map do |rel|
    File.join(prism_root, rel)
  end

  files = (bundle_files + gem_mrblib + prism_files).select do |file|
    File.file?(file)
  end

  consts = Set.new
  calls = Set.new

  walk = nil
  walk = lambda do |node|
    return unless node.is_a?(Prism::Node)
    case node
    when Prism::ConstantReadNode
      consts << node.name.to_s
    when Prism::ConstantPathNode
      consts << node.name.to_s if node.name
    when Prism::CallNode
      calls << node.name.to_s
    end
    node.compact_child_nodes.each do |child|
      walk.call(child)
    end
  end

  files.each do |file|
    walk.call(Prism.parse_file(file).value)
  end

  # Locate which mruby gems provide the symbols we saw.
  needs = Set.new
  always = %w[mruby-encoding mruby-bigint] # encoding: serializer; bigint: host shim ABI
  always.each do |gem|
    needs << gem
  end

  gems_dir = File.join(mruby_src, "mrbgems")
  Dir.children(gems_dir).sort.each do |name|
    next unless name.start_with?("mruby-")
    dir = File.join(gems_dir, name)
    next unless File.directory?(dir)

    sources = Dir[File.join(dir, "**/*.{c,h,rb}")].map do |path|
      File.read(path, mode: "rb") rescue ""
    end.join("\n")
    next if sources.empty?

    matched = calls.any? do |method|
      sources.include?("\"#{method}\"") || sources.include?(":#{method}")
    end
    matched ||= consts.any? do |const_name|
      sources.include?("\"#{const_name}\"")
    end

    needs << name if matched
  end

  # Keep only gems that exist and drop ones that are clearly not for this target.
  drop = %w[
    mruby-bin-mrbc mruby-bin-mruby mruby-bin-mirb mruby-bin-strip mruby-bin-config
    mruby-test mruby-bintest
    mruby-io mruby-io-ftype mruby-dir mruby-socket mruby-errno mruby-env
    mruby-exit mruby-sleep
  ]
  drop.each do |gem|
    needs.delete(gem)
  end

  # mruby-compiler is pulled by mruby-prism gem dep; keep it out of the
  # explicit list here, mruby build resolves the dependency.
  needs.delete("mruby-compiler")

  # Resolve gem dependencies from mrbgem.rake files.
  changed = true
  while changed
    changed = false
    needs.to_a.each do |name|
      gemspec = File.join(gems_dir, name, "mrbgem.rake")
      next unless File.file?(gemspec)
      File.read(gemspec, mode: "rb").scan(/add_dependency\(['"]([^'"]+)['"]/).flatten.each do |dep|
        next if needs.include?(dep)
        next unless File.directory?(File.join(gems_dir, dep))
        needs << dep
        changed = true
      end
    end
  end

  drop.each do |gem|
    needs.delete(gem)
  end
  needs.delete("mruby-compiler")

  gems = needs.to_a.sort
  $stderr.puts "scanned #{files.size} files; located #{gems.size} gems"
  gems
end
