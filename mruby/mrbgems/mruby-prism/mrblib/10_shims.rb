unless defined?(StringIO)
  class StringIO
    attr_accessor :pos

    def initialize(string)
      @string = string
      @pos = 0
    end

    def getbyte
      @string.getbyte(@pos).tap do
        @pos += 1
      end
    end

    def read(n = nil)
      if n.nil?
        @string.byteslice(@pos, @string.bytesize - @pos).tap do
          @pos = @string.bytesize
        end
      else
        @string.byteslice(@pos, n).tap do
          @pos += n
        end
      end
    end

    def eof?
      @pos >= @string.bytesize
    end
  end
end

unless Encoding.respond_to?(:find)
  def Encoding.find(name)
    case name.to_s.upcase.tr("_", "-")
    when "BINARY", "ASCII-8BIT" then Encoding::BINARY
    when "US-ASCII", "ASCII"    then Encoding::US_ASCII
    else                             Encoding::UTF_8
    end
  end
end

unless Kernel.method_defined?(:warn) || Kernel.private_method_defined?(:warn)
  module Kernel
    def warn(*messages, **)
      messages.each do |m|
        puts m
      end
    end
  end
end

unless defined?(IO)
  class IO; end
end
