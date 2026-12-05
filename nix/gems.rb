# The gem set and defines for the mruby this binary embeds, kept apart from
# the toolchain so the native and wasm builds are the same interpreter.
#
# Everything here computes: no mruby-io, mruby-dir, mruby-socket,
# mruby-process, mruby-signal, mruby-env or mruby-errno, because none of them
# build for wasm32-wasi, which has no operating system under it. The guest
# gets its stdout from go-mruby-pure's wasi puts gem; everything else the
# transpiler needs from the outside world crosses from Go.
#
# MRC_DEBUG is what keeps Prism's serializer. mruby-compiler otherwise
# compiles Prism with PRISM_BUILD_MINIMAL, which becomes
# PRISM_EXCLUDE_SERIALIZATION in prism/excludes.h and drops pm_serialize() --
# the entry point Prism's Ruby AST is built from, and so what syntax_tree's
# parser ultimately stands on.
#
# mruby-encoding is here because that deserializer asks strings for #encoding
# and #force_encoding, which no gembox carries.
conf.cc.defines << 'MRC_DEBUG'
conf.gembox 'stdlib'
conf.gembox 'stdlib-ext'
conf.gembox 'math'
conf.gembox 'metaprog'
conf.gem core: 'mruby-encoding'
conf.gem ENV.fetch('MRUBY_PRISM_GEM')
