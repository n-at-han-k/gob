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

    def value!
      if success?
        value
      else
        raise SyntaxError, errors.join("\n")
      end
    end
  end
end

module Prism
  class << self
    alias_method :_dump_raw, :dump

    def dump(source)
      _dump_raw(source).force_encoding(Encoding::BINARY)
    end
  end
end

module Prism
  def self.load(source, serialized, freeze = false)
    Serialize.load_parse(source, serialized, freeze)
  end

  class << self
    alias_method :parse_handle, :parse

    def parse(source, **)
      load(source, dump(source))
    end
  end
end
