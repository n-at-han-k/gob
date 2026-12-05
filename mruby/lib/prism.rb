#!/usr/bin/env ruby
PRISM = ENV.fetch("PRISM_LIB")
GEM = ENV.fetch("MRUBY_PRISM_GEM")
SRC = File.join(PRISM, "lib", "prism")
OUT = File.join(GEM, "mrblib")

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

SKIP = /\A\s*(require|require_relative)\s|\A\s*autoload\s|\A\s*private_constant/

missing = FILES.reject { |f| File.file?(File.join(SRC, f)) }
unless missing.empty?
  abort "missing from prism: #{missing.join(', ')}"
end

require "fileutils"
FileUtils.mkdir_p(OUT)

FILES.each_with_index do |rel, i|
  name = format("%02d_%s", 20 + i, rel.tr("/", "_"))
  dst = File.join(OUT, name)
  body = File.binread(File.join(SRC, rel))

  File.open(dst, "wb") do |io|
    io.write("# Prism's #{rel}, compiled into libmruby.a by mrbc.\n")
    body.each_line { |line| io.write(line) unless line =~ SKIP }
  end
end

puts "mrblib: #{FILES.size} Prism files"
