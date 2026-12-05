# The few CRuby things Prism's Ruby library needs that mruby has not got.
# Compiled into libmruby.a ahead of Prism's own files, which is why it is
# numbered below them.

# Prism's serializer reads the AST out of a byte buffer. It carries a pure
# Ruby FastStringIO for TruffleRuby and otherwise reaches for ::StringIO,
# which mruby has not got. Only these four methods are used, and mruby's
# String has getbyte/byteslice/bytesize to build them on.
unless defined?(StringIO)
  class StringIO
    attr_accessor :pos

    def initialize(string)
      @string = string
      @pos = 0
    end

    def getbyte
      byte = @string.getbyte(@pos)
      @pos += 1
      byte
    end

    def read(n = nil)
      if n.nil?
        slice = @string.byteslice(@pos, @string.bytesize - @pos)
        @pos = @string.bytesize
      else
        slice = @string.byteslice(@pos, n)
        @pos += n
      end
      slice
    end

    def eof?
      @pos >= @string.bytesize
    end
  end
end

# Prism resolves the encoding named in the serialized stream with
# Encoding.find. mruby-encoding ships the constants but not the lookup, and
# it only really distinguishes UTF-8 from binary, so map onto what it has and
# treat anything else as UTF-8 rather than raising.
unless Encoding.respond_to?(:find)
  def Encoding.find(name)
    case name.to_s.upcase.tr("_", "-")
    when "BINARY", "ASCII-8BIT" then Encoding::BINARY
    when "US-ASCII", "ASCII"    then Encoding::US_ASCII
    else                             Encoding::UTF_8
    end
  end
end

# Kernel#warn comes from mruby-io, which a wasm32-wasi build cannot carry.
# Prism's warn polyfill wraps this method to add the `category:` keyword, so
# it has to exist before that runs.
unless Kernel.method_defined?(:warn) || Kernel.private_method_defined?(:warn)
  module Kernel
    def warn(*messages, **)
      messages.each { |m| puts m }
      nil
    end
  end
end

# Prism's Ripper lexer accepts an IO as well as a String and tests for it
# with `source.is_a?(IO)`. IO comes from mruby-io, so without it the constant
# is absent and the test raises before it can answer false. A class nothing
# is an instance of makes it answer false.
unless defined?(IO)
  class IO; end
end
