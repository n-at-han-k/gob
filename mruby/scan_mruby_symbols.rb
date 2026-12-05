def scan_mruby_gems(root, out)
  $LOAD_PATH.unshift("#{out}/syntax-tree-src/lib", "#{out}/prettier-print-src/lib")
  require_relative "lib/symbol_scanner"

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

  symbols = files.flat_map { |f| SymbolScanner.for(f) }.flatten.compact.uniq

  gems_dir = "#{out}/mruby-src/mrbgems"
  gems = %w[mruby-encoding mruby-bigint]

  Dir.children(gems_dir).each do |name|
    next unless name.start_with?("mruby-")
    next if name.start_with?("mruby-bin-", "mruby-test", "mruby-bintest", "mruby-benchmark", "mruby-dir", "mruby-io", "mruby-socket", "mruby-signal", "mruby-sleep", "mruby-task", "mruby-env", "mruby-errno", "mruby-process", "mruby-warning")

    source = Dir["#{gems_dir}/#{name}/**/*.{c,rb}"].map { |f| File.binread(f) }.join
    gems << name if symbols.any? { |sym| source.include?(sym) }
  end

  gems.uniq.sort
end
