require "set"
require "prism"

def scan_mruby_gems(root, syntax_tree, prettier_print)
  shims = File.join(root, "lib", "build_shims")
  lib = File.join(root, "lib")
  st = File.join(syntax_tree, "lib", "syntax_tree")
  pp = File.join(prettier_print, "lib")

  bundle_files = [
    "#{shims}/ripper_order.rb",
    "#{pp}/prettier_print.rb",
    "#{pp}/prettier_print/single_line.rb",
    "#{st}/node.rb",
    "#{st}/basic_visitor.rb",
    "#{st}/visitor.rb",
    "#{st}/parser.rb",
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

  out = File.dirname(syntax_tree)
  gem_mrblib = Dir[File.join(out, "mruby-prism", "mrblib", "**", "*.rb")].sort

  files = (bundle_files + gem_mrblib).select { |f| File.file?(f) }
  abort "no source files found for mruby gem scan" if files.empty?

  const_reads = Hash.new { |h, k| h[k] = [] }
  call_names = Hash.new { |h, k| h[k] = [] }

  walk = nil
  walk = lambda do |node, path|
    return unless node.is_a?(Prism::Node)

    case node
    when Prism::ConstantReadNode
      const_reads[node.name.to_s] << path
    when Prism::ConstantPathNode
      const_reads[node.name.to_s] << path if node.name
    when Prism::CallNode
      call_names[node.name.to_s] << path
    end

    node.compact_child_nodes.each { |child| walk.call(child, path) }
  end

  files.each do |path|
    result = Prism.parse_file(path)
    walk.call(result.value, path)
  end

  always = %w[mruby-encoding mruby-bigint]
  needs = Hash.new { |h, k| h[k] = Set.new }
  note = lambda { |gem, reason| needs[gem] << reason }

  note.call("mruby-struct", "Struct.new") if const_reads.key?("Struct")
  note.call("mruby-enumerator", "Enumerator") if const_reads.key?("Enumerator")
  note.call("mruby-set", "Set") if const_reads.key?("Set")
  note.call("mruby-fiber", "Fiber") if const_reads.key?("Fiber")
  note.call("mruby-random", "Random") if const_reads.key?("Random")
  note.call("mruby-time", "Time") if const_reads.key?("Time")
  note.call("mruby-data", "Data") if const_reads.key?("Data")
  note.call("mruby-objectspace", "ObjectSpace") if const_reads.key?("ObjectSpace")
  note.call("mruby-rational", "Rational") if const_reads.key?("Rational")
  note.call("mruby-complex", "Complex") if const_reads.key?("Complex")
  note.call("mruby-bigint", "Integer(bigint)") if const_reads.key?("Bigint")
  note.call("mruby-math", "Math") if const_reads.key?("Math")
  note.call("mruby-regexp", "Regexp") if const_reads.key?("Regexp")
  note.call("mruby-encoding", "Encoding") if const_reads.key?("Encoding")
  note.call("mruby-compar-ext", "Comparable") if const_reads.key?("Comparable")
  note.call("mruby-enum-ext", "Enumerable") if const_reads.key?("Enumerable")

  string_ext = %w[delete_prefix delete_suffix delete_prefix! delete_suffix! match? start_with? end_with? lstrip rstrip lstrip! rstrip! strip! chomp! squeeze squeeze! tr tr! tr_s tr_s! each_line lines prepend]
  string_ext.each { |m| note.call("mruby-string-ext", m) if call_names.key?(m) }

  array_ext = %w[dig fetch_values union difference intersection flatten flatten! compact! uniq! rotate rotate! shuffle shuffle! sample bsearch bsearch_index prepend append]
  array_ext.each { |m| note.call("mruby-array-ext", m) if call_names.key?(m) }

  hash_ext = %w[dig fetch_values transform_keys transform_keys! transform_values transform_values! slice except compact compact! merge! deep_merge]
  hash_ext.each { |m| note.call("mruby-hash-ext", m) if call_names.key?(m) }

  %w[clamp between?].each { |m| note.call("mruby-compar-ext", m) if call_names.key?(m) }
  %w[ceildiv positive? negative?].each { |m| note.call("mruby-numeric-ext", m) if call_names.key?(m) }

  enum_ext = %w[filter_map tally sum zip grep_v take_while drop_while uniq minmax minmax_by chain]
  enum_ext.each { |m| note.call("mruby-enum-ext", m) if call_names.key?(m) }

  note.call("mruby-enum-lazy", "lazy") if call_names.key?("lazy")
  note.call("mruby-enum-chain", "chain") if call_names.key?("chain")

  kernel_ext = %w[then yield_self itself tap loop Integer Float String Array Hash fail warn caller catch throw]
  kernel_ext.each { |m| note.call("mruby-kernel-ext", m) if call_names.key?(m) }

  note.call("mruby-pack", "pack") if call_names.key?("pack")
  note.call("mruby-pack", "unpack") if call_names.key?("unpack") || call_names.key?("unpack1")

  note.call("mruby-sprintf", "format/sprintf") if call_names.key?("format") || call_names.key?("sprintf")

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

  note.call("mruby-enumerator", "to_enum/enum_for") if call_names.key?("to_enum") || call_names.key?("enum_for")

  deps = {
    "mruby-enumerator" => %w[mruby-fiber],
    "mruby-enum-lazy" => %w[mruby-enumerator mruby-fiber],
    "mruby-enum-chain" => %w[mruby-enumerator mruby-fiber]
  }

  changed = true
  while changed
    changed = false
    needs.keys.each do |gem|
      (deps[gem] || []).each do |dep|
        unless needs.key?(dep)
          needs[dep] << "required by #{gem}"
          changed = true
        end
      end
    end
  end

  always.each { |g| needs[g] << "required" }

  baseline = %w[mruby-compar-ext mruby-numeric-ext mruby-range-ext mruby-symbol-ext mruby-class-ext mruby-toplevel-ext]
  baseline.each { |g| needs[g] << "baseline stdlib ext" }

  needs.keys.sort
end
