MRuby::Gem::Specification.new('mruby-prism') do |spec|
  spec.license = 'MIT'
  spec.author  = 'mruby-go template'
  spec.summary = 'Prism AST exposed to Ruby'

  # Prism is already compiled into libmruby.a by mruby-compiler, which keeps
  # its headers private. Reach them where that gem has them: the submodule's
  # checked-in include/, plus the generated headers the template step writes
  # into the build root.
  compiler_dir = "#{build.root}/mrbgems/mruby-compiler"
  spec.cc.include_paths << "#{compiler_dir}/lib/prism/include"
  spec.cc.include_paths << "#{build.build_root}/prism/include"

  # Matches how mruby-compiler builds Prism, so the headers describe the
  # objects that are actually linked in.
  spec.cc.defines << 'PRISM_XALLOCATOR'
  unless spec.cc.defines.include?('MRC_DEBUG')
    spec.cc.defines += %w[PRISM_BUILD_MINIMAL]
  end

  spec.add_dependency('mruby-compiler', core: 'mruby-compiler')
end
