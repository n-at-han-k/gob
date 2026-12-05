OS_DEPENDENT_WASM_EXCLUSIONS = %w[
  mruby-dir mruby-io mruby-socket mruby-signal mruby-sleep mruby-task
  mruby-env mruby-errno mruby-process mruby-warning
]

ALREADY_PROVIDED_GEMS = %w[mruby-compiler mruby-prism]

def gem_dependencies(mruby_src, name)
  path = "#{mruby_src}/mrbgems/#{name}/mrbgem.rake"
  return [] unless File.file?(path)

  File.read(path).scan(/add_dependency\s*\(?\s*['"]([\w-]+)['"]/).flatten
end

def depends_on_excluded?(mruby_src, name, excluded, seen = Set.new)
  return false unless seen.add?(name)

  gem_dependencies(mruby_src, name).any? do |dep|
    excluded.include?(dep) || depends_on_excluded?(mruby_src, dep, excluded, seen)
  end
end

def scan_mruby_gems(root, out)
  $LOAD_PATH.unshift("#{out}/syntax-tree-src/lib", "#{out}/prettier-print-src/lib")
  require_relative "lib/symbol_scanner"
  require_relative "lib/gem_definitions"

  shims = "#{root}/lib/build_shims"
  st = "#{out}/syntax-tree-src/lib/syntax_tree"
  pp = "#{out}/prettier-print-src/lib"
  prism = "#{out}/mruby-prism/mrblib"

  files = [
    "#{shims}/ripper_order.rb",
    "#{pp}/prettier_print.rb",
    "#{pp}/prettier_print/single_line.rb",
    "#{st}/node.rb",
    "#{st}/basic_visitor.rb",
    "#{st}/visitor.rb",
    "#{st}/parser.rb",
    "#{shims}/syntax_tree_entry.rb",
    "#{root}/lib/syntax_tree/go.rb",
    "#{root}/lib/syntax_tree/go/node.rb",
    "#{root}/lib/syntax_tree/go/nodes.rb",
    "#{root}/lib/syntax_tree/go/visitor.rb",
    "#{root}/lib/syntax_tree/go/format.rb",
    "#{root}/lib/syntax_tree/go/pretty_print_visitor.rb",
    "#{root}/lib/syntax_tree/go/match_visitor.rb",
    "#{root}/lib/gob/version.rb",
    "#{root}/lib/gob/ruby_parser.rb",
    "#{root}/lib/gob/transpilation/context.rb",
    "#{root}/lib/gob/transpilation/runner.rb",
    "#{root}/lib/gob/go/printer.rb",
    "#{shims}/gob_entry.rb",
    "#{prism}/10_shims.rb",
    "#{prism}/20_polyfill_byteindex.rb",
    "#{prism}/21_polyfill_warn.rb",
    "#{prism}/22_polyfill_unpack1.rb",
    "#{prism}/23_node.rb",
    "#{prism}/24_visitor.rb",
    "#{prism}/25_node_ext.rb",
    "#{prism}/26_parse_result_errors.rb",
    "#{prism}/27_parse_result_newlines.rb",
    "#{prism}/28_parse_result.rb",
    "#{prism}/29_serialize.rb",
    "#{prism}/30_dispatcher.rb",
    "#{prism}/31_reflection.rb",
    "#{prism}/32_compiler.rb",
    "#{prism}/33_translation.rb",
    "#{prism}/34_translation_ripper.rb",
    "#{prism}/35_translation_ripper_lexer.rb",
    "#{prism}/36_translation_ripper_shim.rb",
    "#{prism}/90_prism.rb"
  ]

  used = Set.new
  files.each do |f|
    constants, calls = SymbolScanner.for(f)
    used.merge(constants)
    used.merge(calls)
  end

  mruby_src = "#{out}/mruby-src"
  operators = GemDefinitions.operator_table(mruby_src)
  used -= GemDefinitions.core(mruby_src, operators)

  gems = Set.new(%w[mruby-bigint])

  Dir.children("#{mruby_src}/mrbgems").each do |name|
    next unless name.start_with?("mruby-")
    next if name.start_with?("mruby-bin-", "mruby-test", "mruby-bintest", "mruby-benchmark")
    next if OS_DEPENDENT_WASM_EXCLUSIONS.include?(name) || ALREADY_PROVIDED_GEMS.include?(name)
    next if depends_on_excluded?(mruby_src, name, OS_DEPENDENT_WASM_EXCLUSIONS)

    defines = GemDefinitions.for_gem("#{mruby_src}/mrbgems/#{name}", operators)
    gems << name unless (defines & used).empty?
  end

  gems.to_a.sort
end
