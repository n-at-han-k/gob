module Prism
  def self.load(source, serialized, freeze = false)
    Serialize.load_parse(source, serialized, freeze)
  end

  class << self
    alias_method :parse_handle, :parse

    def parse(source, **)
      load(source, dump(source))
    end

    def parse_file(path, **) = parse(File.read(path))
  end
end
