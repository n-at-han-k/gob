#!/usr/bin/env ruby
# Copy Prism's Ruby library into the mruby-prism gem's mrblib, so mrbc
# compiles it into libmruby.a at build time instead of it riding along as
# source in the transpiler bundle.
#
#   ruby nix/prism-mrblib.rb <prism-lib-dir> <gem-dir>
#
# The names are numbered because an mrbgem compiles mrblib/**/*.rb in sorted
# order and Prism's files depend on each other: a class body naming a
# constant needs it defined already.
abort "usage: prism-mrblib.rb <prism-lib> <gem-dir>" unless ARGV.size == 2
PRISM, GEM = ARGV
SRC = File.join(PRISM, "prism")
OUT = File.join(GEM, "mrblib")

# In load order. Left out on purpose:
#
#   polyfill/scan_byte  patches StringScanner, which mruby has not got
#   parser/*, ruby_parser, lex_compat, pattern, relocation, desugar_compiler,
#   dot_visitor, inspect_visitor, mutation_compiler, node_find, string_query
#                       other translations and tools nothing here calls
#   translation/ripper/sexp.rb, filter.rb
#                       the SexpBuilder and Filter variants nothing here uses,
#                       and sexp.rb reads the $' post-match global, which
#                       mruby does not set
FILES = %w[
  polyfill/byteindex.rb
  polyfill/warn.rb
  polyfill/unpack1.rb
  node.rb
  visitor.rb
  node_ext.rb
  parse_result/errors.rb
  parse_result/newlines.rb
  parse_result.rb
  serialize.rb
  dispatcher.rb
  reflection.rb
  compiler.rb
  translation.rb
  translation/ripper.rb
  translation/ripper/lexer.rb
  translation/ripper/shim.rb
]

# `require` has no meaning in a gem's mrblib, `autoload` needs
# Kernel#require, and `private_constant` fires before a definition compiled
# later in the same gem has been reached.
SKIP = /\A\s*(require|require_relative)\s|\A\s*autoload\s|\A\s*private_constant/

missing = FILES.reject { |f| File.file?(File.join(SRC, f)) }
abort "missing from prism: #{missing.join(', ')}" unless missing.empty?

require "fileutils"
FileUtils.mkdir_p(OUT)

FILES.each_with_index do |rel, i|
  # 20 onwards: the gem's own shims sit below at 10, and mruby-prism's
  # prism.rb above at 90.
  name = format("%02d_%s", 20 + i, rel.tr("/", "_"))
  dst = File.join(OUT, name)
  # Binary: a build sandbox has no locale, so Ruby defaults to US-ASCII and
  # any UTF-8 byte in a source file raises on read.
  body = File.binread(File.join(SRC, rel))
  File.open(dst, "wb") do |io|
    io.write("# Prism's #{rel}, compiled into libmruby.a by mrbc.\n")
    body.each_line { |line| io.write(line) unless line =~ SKIP }
  end
end

puts "mrblib: #{FILES.size} Prism files"
