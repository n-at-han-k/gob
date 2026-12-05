# Generated from an AST scan of the embedded Ruby sources.
# Regenerate: ruby nix/scan_mruby_symbols.rb --prism-lib <prism-lib> --emit-gems nix/gems.rb --manifest nix/mruby_gems.json
#
# Scanned 34 files; 21 gems selected (evidenced + baseline + deps).
conf.cc.defines << 'MRC_DEBUG'

# Gems required by the scanned Ruby (see nix/mruby_gems.json for evidence).
conf.gem core: 'mruby-array-ext'
conf.gem core: 'mruby-bigint'
conf.gem core: 'mruby-class-ext'
conf.gem core: 'mruby-compar-ext'
conf.gem core: 'mruby-enum-ext'
conf.gem core: 'mruby-enumerator'
conf.gem core: 'mruby-fiber'
conf.gem core: 'mruby-hash-ext'
conf.gem core: 'mruby-kernel-ext'
conf.gem core: 'mruby-metaprog'
conf.gem core: 'mruby-numeric-ext'
conf.gem core: 'mruby-object-ext'
conf.gem core: 'mruby-pack'
conf.gem core: 'mruby-proc-ext'
conf.gem core: 'mruby-range-ext'
conf.gem core: 'mruby-regexp'
conf.gem core: 'mruby-sprintf'
conf.gem core: 'mruby-string-ext'
conf.gem core: 'mruby-symbol-ext'
conf.gem core: 'mruby-toplevel-ext'

# Encoding is needed because the serializer asks strings for #encoding and
# #force_encoding, which no gembox carries.
conf.gem core: 'mruby-encoding'

conf.gem ENV.fetch('MRUBY_PRISM_GEM')
