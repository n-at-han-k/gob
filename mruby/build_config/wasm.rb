load File.expand_path("../lib/symbol_scanner.rb", __dir__)

MRuby::Lockfile.disable

WASM_HOST_OS_GEMS = %w[
  mruby-bin-mrbc
  mruby-bin-mruby
  mruby-bin-mirb
  mruby-bin-strip
  mruby-bin-config
  mruby-test
  mruby-bintest
  mruby-io
  mruby-dir
  mruby-socket
  mruby-errno
  mruby-env
  mruby-exit
  mruby-sleep
  mruby-compiler
]

def wasm_gems(evidenced_gems)
  gems_dir = File.join(ENV.fetch('MRUBY_SRC'), 'mrbgems')
  needs = Set.new(evidenced_gems) + %w[
    mruby-encoding
    mruby-bigint
  ] - WASM_HOST_OS_GEMS

  changed = true
  while changed
    changed = false
    needs.to_a.each do |name|
      gemspec = File.join(gems_dir, name, 'mrbgem.rake')
      unless File.file?(gemspec)
        next
      end
      File.read(gemspec, mode: 'rb').scan(/add_dependency\(['"]([^'"]+)['"]/).flatten.each do |dep|
        if needs.include?(dep)
          next
        end
        unless File.directory?(File.join(gems_dir, dep))
          next
        end
        needs << dep
        changed = true
      end
    end
  end

  (needs - WASM_HOST_OS_GEMS).sort
end

MRuby::Build.new do |conf|
  conf.toolchain
  conf.build_mrbc_exec
  conf.disable_libmruby
end

MRuby::CrossBuild.new('wasm32-wasi') do |conf|
  tools = File.join(ENV.fetch('GO_MRUBY_PURE'), 'tools')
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

  wasm_gems(scan_mruby_gems).each do |gem|
    conf.gem core: gem
  end
  conf.gem ENV.fetch('MRUBY_PRISM_GEM')
  conf.gem File.join(ENV.fetch('GO_MRUBY_PURE'), 'wasm', 'mruby-wasi-puts')
end.instance_eval do
  shim_obj = File.join(build_dir, 'shim.o')
  file shim_obj => [ENV.fetch('SHIM_SRC'), MRUBY_CONFIG, libmruby_static] do
    cc.run(shim_obj, ENV.fetch('SHIM_SRC'), %w[MRB_USE_BIGINT],
           [File.join(build_dir, 'include')])
  end
  task :all => shim_obj
end
