load File.expand_path('../scan_mruby_symbols.rb', __dir__)

MRuby::Lockfile.disable

OUT = File.expand_path('../out', __dir__)
GO_MRUBY_PURE = File.join(OUT, 'go-mruby-pure')

MRuby::Build.new do |conf|
  conf.toolchain
  conf.build_mrbc_exec
  conf.disable_libmruby
end

MRuby::CrossBuild.new('wasm32-wasi') do |conf|
  tools = File.join(GO_MRUBY_PURE, 'tools')
  conf.cc.command = File.join(tools, 'mruby-cc.sh')
  conf.linker.command = File.join(tools, 'mruby-cc.sh')
  conf.archiver.command = File.join(tools, 'mruby-ar.sh')
  conf.archiver.archive_options = 'rcs "%{outfile}" %{objs}'
  conf.exts.executable = '.wasm'

  conf.cc.defines << 'MRB_INT32'
  conf.cc.defines << 'MRB_WORD_BOXING'
  conf.cc.defines << 'MRB_UTF8_STRING'
  conf.cc.defines << 'MRB_USE_DEBUG_HOOK'
  conf.cc.defines << 'MRC_DEBUG'

  scan_mruby_gems(File.expand_path('../..', __dir__), File.join(OUT, 'syntax-tree-src'), File.join(OUT, 'prettier-print-src')).each do |gem|
    conf.gem core: gem
  end
  conf.gem File.join(OUT, 'mruby-prism')
  conf.gem File.join(GO_MRUBY_PURE, 'wasm', 'mruby-wasi-puts')
end
