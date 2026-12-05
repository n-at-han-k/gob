load File.expand_path("../mruby-wasm/scan_mruby_symbols.rb", __dir__)

MRuby::Lockfile.disable

MRuby::Build.new do |conf|
  conf.toolchain
  conf.build_mrbc_exec
  conf.cc.defines << 'MRB_INT32'
  conf.cc.defines << 'MRB_WORD_BOXING'
  conf.cc.defines << 'MRB_UTF8_STRING'
  conf.cc.defines << 'MRB_USE_DEBUG_HOOK'
  conf.cc.defines << 'MRC_DEBUG'
  scan_mruby_gems.each do |gem|
    conf.gem core: gem
  end
  conf.gem ENV.fetch('MRUBY_PRISM_GEM')
end
