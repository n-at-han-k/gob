module Prism
  class Node
    include Enumerable

    # Depth-first over self and every descendant.
    def each(&block)
      if block
        yield self
        child_nodes.each { |child| child.each(&block) }
        self
      else
        to_enum(:each)
      end
    end

    def end_offset = start_offset + length

    def to_s = slice
  end

  class Result
    def failure? = !success?

    # Raises unless the parse was clean, the way a parser front end wants it.
    def value!
      unless success?
        raise SyntaxError, errors.join("\n")
      end
      value
    end
  end
end

module Prism
  class << self
    # Prism's Ruby deserializer asserts the buffer is BINARY
    # (`raise unless serialized.encoding == Encoding::BINARY` in
    # Serialize::Loader#initialize). mruby hands back a UTF-8 string from
    # mrb_str_new, so relabel it here rather than in C, where mruby's encoding
    # support is thinner.
    alias_method :_dump_raw, :dump

    def dump(source)
      _dump_raw(source).force_encoding(Encoding::BINARY)
    end
  end
end

module Prism
  # Prism.load / Prism.parse, as prism.rb defines them over the C extension.
  # Here the C side is this gem's Prism.dump.
  def self.load(source, serialized, freeze = false)
    Serialize.load_parse(source, serialized, freeze)
  end

  class << self
    # The C Prism.parse returns this gem's own handle; the Ruby library's
    # Prism.parse returns a ParseResult carrying the typed node tree, which is
    # what Prism::Translation::Ripper walks. Keep both.
    alias_method :parse_handle, :parse

    def parse(source, **)
      load(source, dump(source))
    end
  end
end
