# The Prism entry points the Ruby side normally gets from prism.rb, defined
# over Prism.dump from the mruby-prism gem.
module Prism
  def self.load(source, serialized, freeze = false)
    Serialize.load_parse(source, serialized, freeze)
  end

  # Prism.parse in the gem's sense: a ParseResult with the typed node tree,
  # not the mruby-prism C handle. The C Prism.parse is kept as parse_handle.
  class << self
    alias_method :parse_handle, :parse

    def parse(source, **)
      load(source, dump(source))
    end

    def parse_file(path, **) = parse(File.read(path))
  end
end
