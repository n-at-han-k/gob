MRuby::Lockfile.disable

MRuby::Build.new do |conf|
  conf.toolchain
  conf.build_mrbc_exec
  conf.disable_libmruby
end

MRuby::CrossBuild.new('wasm32-wasi') do |conf|
  tools = File.join('@go-mruby-pure@', 'tools')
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

  conf.gem '/tmp/mruby-prism'
  conf.gem core: 'mruby-bigint'
  conf.gem core: 'mruby-regexp'
  conf.gem File.join('@go-mruby-pure@', 'wasm', 'mruby-wasi-puts')
end
