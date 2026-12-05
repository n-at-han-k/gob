#!/usr/bin/env ruby
# frozen_string_literal: true

# Scans the Ruby source that runs inside the embedded mruby VM and reports
# which mruby gems/features it actually needs.
#
# It parses every file with Prism and walks the AST (no string greps) to
# collect constant references and method calls. That inventory is then
# mapped onto mruby's core gems so the build can include only what the
# transpiler really uses instead of whole gemboxes.
#
# Usage:
#   ruby nix/scan_mruby_symbols.rb [--manifest nix/mruby_gems.json] [--prism-lib PATH] [files...]
#
# With no files it scans the bundle sources (nix/assemble.rb's list) plus
# the mruby-prism gem's own mrblib. Pass --prism-lib to also scan the
# Prism Ruby library that gets compiled into the gem (the generated
# lib/prism tree); in the nix build that is the prismLib store path.
#
# The manifest it writes is read by nix/gems.rb.

require "json"
require "optparse"
require "set"
require "prism"

ROOT = File.expand_path("../..", __dir__)

options = {
  manifest: nil,
  prism_lib: nil,
  verbose: false
}

parser = OptionParser.new do |o|
  o.on("--manifest PATH", "write the gem manifest JSON here") { |v| options[:manifest] = v }
  o.on("--emit-gems PATH", "write a mruby build_config gems.rb here") { |v| options[:emit_gems] = v }
  o.on("--prism-lib PATH", "scan Prism's Ruby library under PATH/lib/prism") { |v| options[:prism_lib] = v }
  o.on("--verbose", "print every symbol") { options[:verbose] = true }
  o.on("-h", "--help") { puts o; exit }
end
parser.parse!(ARGV)

# --- source list ---------------------------------------------------------
# Mirrors nix/assemble.rb (the bundle) plus the mruby-prism gem mrblib.
# Kept explicit so the scan covers exactly what ends up in the VM.

SHIMS = File.join(ROOT, "nix", "gob", "shims")
LIB = File.join(ROOT, "lib")

bundle_files = [
  "#{SHIMS}/ripper_order.rb",
  "#{LIB}/syntax_tree/node.rb",
  "#{LIB}/syntax_tree/basic_visitor.rb",
  "#{LIB}/syntax_tree/visitor.rb",
  "#{LIB}/syntax_tree/parser.rb",
  "#{SHIMS}/syntax_tree_entry.rb",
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
  "#{SHIMS}/gob_entry.rb"
]

gem_mrblib = Dir[File.join(ROOT, "nix/mruby-prism/mrblib/**/*.rb")].sort

prism_files = []
if options[:prism_lib]
  prism_root = File.join(options[:prism_lib], "lib", "prism")
  # Same set prism-mrblib.rb copies into the gem.
  %w[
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
  ].each do |rel|
    path = File.join(prism_root, rel)
    prism_files << path if File.file?(path)
  end
end

files = if ARGV.empty?
  (bundle_files + gem_mrblib + prism_files).select { |f| File.file?(f) }
else
  ARGV.flat_map { |a| File.directory?(a) ? Dir[File.join(a, "**/*.rb")].sort : [a] }
end

if files.empty?
  warn "no source files found"
  exit 1
end

unless options[:prism_lib]
  warn "note: --prism-lib not given; Prism's generated Ruby library was not scanned"
  warn "      (pass the generated prism source root to include it)"
end

# --- AST walk ------------------------------------------------------------

const_reads = Hash.new { |h, k| h[k] = [] }  # "Foo" => [locations]
call_names  = Hash.new { |h, k| h[k] = [] }  # :foo  => [locations]
defs        = Set.new

# A small visitor over Prism nodes. We only need names, not semantics.
walk = nil
walk = lambda do |node, path|
  return unless node.is_a?(Prism::Node)

  case node
  when Prism::ConstantReadNode
    const_reads[node.name.to_s] << path
  when Prism::ConstantPathNode
    # record the leaf and the full path head (e.g. Encoding)
    const_reads[node.name.to_s] << path if node.name
    # walk parts for nested reads
  when Prism::CallNode
    call_names[node.name.to_s] << path
  when Prism::DefNode
    defs << node.name.to_s
  end

  node.compact_child_nodes.each { |child| walk.call(child, path) }
end

files.each do |path|
  result = Prism.parse_file(path)
  walk.call(result.value, path.sub(ROOT + "/", ""))
end

# --- gem mapping ---------------------------------------------------------
# Map observed symbols to the mruby core gem that provides them. Only gems
# that are actually evidenced are included; the rest are left out of the
# build. mruby-encoding and mruby-prism are always required (encoding for
# the serializer, prism for parsing). mruby-bigint is required by the
# go-mruby-pure host shim's i64 ABI (it calls mrb_bint_*), not by Ruby code.

always = %w[mruby-encoding mruby-bigint]

# Each entry: gem => { reason => evidence }
needs = Hash.new { |h, k| h[k] = Set.new }

note = lambda do |gem, reason|
  needs[gem] << reason
end

# constants
note.call("mruby-struct",     "Struct.new")          if const_reads.key?("Struct")
note.call("mruby-enumerator", "Enumerator")          if const_reads.key?("Enumerator")
note.call("mruby-set",        "Set")                 if const_reads.key?("Set")
note.call("mruby-fiber",      "Fiber")               if const_reads.key?("Fiber")
note.call("mruby-random",     "Random")              if const_reads.key?("Random")
note.call("mruby-time",       "Time")                if const_reads.key?("Time")
note.call("mruby-data",       "Data")                if const_reads.key?("Data")
note.call("mruby-objectspace","ObjectSpace")         if const_reads.key?("ObjectSpace")
note.call("mruby-rational",   "Rational")            if const_reads.key?("Rational")
note.call("mruby-complex",    "Complex")             if const_reads.key?("Complex")
note.call("mruby-bigint",     "Integer(bigint)")     if const_reads.key?("Bigint")
note.call("mruby-math",       "Math")                if const_reads.key?("Math")
note.call("mruby-regexp",     "Regexp")              if const_reads.key?("Regexp")
note.call("mruby-encoding",   "Encoding")            if const_reads.key?("Encoding")
note.call("mruby-compar-ext", "Comparable")          if const_reads.key?("Comparable")
note.call("mruby-enum-ext",   "Enumerable")          if const_reads.key?("Enumerable")

# method calls -> extensions
string_ext = %w[delete_prefix delete_suffix delete_prefix! delete_suffix! match? start_with? end_with? lstrip rstrip lstrip! rstrip! strip! chomp! squeeze squeeze! tr tr! tr_s tr_s! each_line lines prepend]
string_ext.each { |m| note.call("mruby-string-ext", "#{m}") if call_names.key?(m) }

array_ext = %w[dig fetch_values union difference intersection flatten flatten! compact! uniq! rotate rotate! shuffle shuffle! sample bsearch bsearch_index prepend append]
array_ext.each { |m| note.call("mruby-array-ext", "#{m}") if call_names.key?(m) }

hash_ext = %w[dig fetch_values transform_keys transform_keys! transform_values transform_values! slice except compact compact! merge! deep_merge]
hash_ext.each { |m| note.call("mruby-hash-ext", "#{m}") if call_names.key?(m) }

%w[clamp between?].each { |m| note.call("mruby-compar-ext", "#{m}") if call_names.key?(m) }
%w[ceildiv positive? negative?].each { |m| note.call("mruby-numeric-ext", "#{m}") if call_names.key?(m) }

enum_ext = %w[filter_map tally sum zip grep_v take_while drop_while uniq minmax minmax_by chain]
enum_ext.each { |m| note.call("mruby-enum-ext", "#{m}") if call_names.key?(m) }

note.call("mruby-enum-lazy", "lazy") if call_names.key?("lazy")
note.call("mruby-enum-chain","chain") if call_names.key?("chain")

kernel_ext = %w[then yield_self itself tap loop Integer Float String Array Hash fail warn caller catch throw]
kernel_ext.each { |m| note.call("mruby-kernel-ext", "#{m}") if call_names.key?(m) }

# pack/unpack
note.call("mruby-pack", "pack")   if call_names.key?("pack")
note.call("mruby-pack", "unpack") if call_names.key?("unpack") || call_names.key?("unpack1")

# sprintf/format
note.call("mruby-sprintf", "format/sprintf") if call_names.key?("format") || call_names.key?("sprintf")

# metaprogramming
meta_methods = %w[
  define_method define_singleton_method class_eval instance_eval module_eval
  class_exec instance_exec module_exec send __send__ public_send
  singleton_method methods singleton_methods
  instance_variable_get instance_variable_set instance_variable_defined?
  remove_instance_variable instance_variables
  const_get const_set const_defined? const_missing remove_const
  class_variable_get class_variable_set class_variables
  alias_method remove_method undef_method
  extend prepend include
  respond_to_missing? method_missing
  module_function
]
meta_methods.each { |m| note.call("mruby-metaprog", m) if call_names.key?(m) }

note.call("mruby-method", "Method") if const_reads.key?("Method") || call_names.key?("method") || call_names.key?("singleton_method")
note.call("mruby-binding", "Binding/binding") if const_reads.key?("Binding") || call_names.key?("binding")
note.call("mruby-proc-binding", "proc.binding") if call_names.key?("binding") && const_reads.key?("Proc")
note.call("mruby-eval", "eval") if call_names.key?("eval")
note.call("mruby-proc-ext", "proc ext") if %w[curry << >>].any? { |m| call_names.key?(m) }
note.call("mruby-class-ext", "class ext") if %w[subclasses ancestors singleton_class].any? { |m| call_names.key?(m) }
note.call("mruby-object-ext", "object ext") if %w[instance_exec tap then yield_self itself].any? { |m| call_names.key?(m) }
note.call("mruby-symbol-ext", "symbol ext") if call_names.key?("to_proc")

# to_enum / enum_for -> enumerator
note.call("mruby-enumerator", "to_enum/enum_for") if call_names.key?("to_enum") || call_names.key?("enum_for")

# --- dependency expansion -----------------------------------------------
# Some mruby gems declare hard dependencies; include them so the manifest
# is self-contained and safe to feed into the build.
DEPS = {
  "mruby-enumerator" => %w[mruby-fiber],
  "mruby-enum-lazy"  => %w[mruby-enumerator mruby-fiber],
  "mruby-enum-chain" => %w[mruby-enumerator mruby-fiber],
}

changed = true
while changed
  changed = false
  needs.keys.each do |gem|
    (DEPS[gem] || []).each do |dep|
      unless needs.key?(dep)
        needs[dep] << "required by #{gem}"
        changed = true
      end
    end
  end
end

# --- report --------------------------------------------------------------

always.each { |g| needs[g] << "required" }

# Small stdlib extension gems that are cheap and commonly assumed by Ruby
# code / Prism's generated API. Keep them when their family is already in
# use, to avoid brittle missing-method surprises.
baseline = %w[
  mruby-compar-ext mruby-numeric-ext mruby-range-ext
  mruby-symbol-ext mruby-class-ext mruby-toplevel-ext
]
# Always include the baseline ext gems: they are small and part of stdlib.
baseline.each { |g| needs[g] << "baseline stdlib ext" }

# Sort for stable output.
gems = needs.keys.sort
manifest = {
  "scanned_files" => files.map { |f| f.sub(ROOT + "/", "") },
  "constants" => const_reads.keys.sort,
  "calls" => call_names.keys.sort,
  "gems" => gems.map { |g| { "gem" => g, "reasons" => needs[g].to_a.sort } },
  "gem_list" => gems,
  "always" => always
}

$stderr.puts "scanned #{files.size} files"
$stderr.puts "  constants: #{const_reads.size}"
$stderr.puts "  call names: #{call_names.size}"
$stderr.puts "  gems (evidenced + baseline + deps): #{gems.join(', ')}"

if options[:verbose]
  $stderr.puts "\n-- constants --"
  const_reads.keys.sort.each { |c| $stderr.puts "  #{c}" }
  $stderr.puts "\n-- calls --"
  call_names.keys.sort.each { |c| $stderr.puts "  #{c}" }
end

json = JSON.pretty_generate(manifest) + "\n"
if options[:manifest]
  File.write(options[:manifest], json)
  $stderr.puts "wrote #{options[:manifest]}"
end

if options[:emit_gems]
  # Emit a gems.rb that the mruby build_config instance_evals. This is the
  # build-system entry point: the nix build generates it from the scan so
  # mruby is compiled with only the gems the embedded Ruby actually needs.
  lines = []
  lines << "# Generated from an AST scan of the embedded Ruby sources."
  lines << "# Regenerate: ruby nix/scan_mruby_symbols.rb --prism-lib <prism-lib> --emit-gems nix/gems.rb --manifest nix/mruby_gems.json"
  lines << "#"
  lines << "# Scanned #{files.size} files; #{needs.size} gems selected (evidenced + baseline + deps)."
  lines << "conf.cc.defines << 'MRC_DEBUG'"
  lines << ""
  lines << "# Gems required by the scanned Ruby (see nix/mruby_gems.json for evidence)."
  gems.each do |g|
    next if g == "mruby-encoding" # added explicitly below with its comment
    lines << "conf.gem core: '#{g}'"
  end
  lines << ""
  lines << "# Encoding is needed because the serializer asks strings for #encoding and"
  lines << "# #force_encoding, which no gembox carries."
  lines << "conf.gem core: 'mruby-encoding'"
  lines << ""
  lines << "conf.gem ENV.fetch('MRUBY_PRISM_GEM')"
  File.write(options[:emit_gems], lines.join("\n") + "\n")
  $stderr.puts "wrote #{options[:emit_gems]}"
end

if !options[:manifest] && !options[:emit_gems]
  puts json
end
