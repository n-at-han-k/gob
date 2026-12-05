MRuby::Gem::Specification.new('mruby-prism') do |spec|
  spec.license = 'MIT'
  spec.author  = 'mruby-go template'
  spec.summary = 'Prism AST exposed to Ruby'

  compiler_dir = "#{build.root}/mrbgems/mruby-compiler"
  spec.cc.include_paths << "#{compiler_dir}/lib/prism/include"
  spec.cc.include_paths << "#{build.build_root}/prism/include"

  spec.cc.defines << 'PRISM_XALLOCATOR'

  unless spec.cc.defines.include?('MRC_DEBUG')
    spec.cc.defines += %w[PRISM_BUILD_MINIMAL]
  end

  spec.add_dependency('mruby-compiler', core: 'mruby-compiler')
end
