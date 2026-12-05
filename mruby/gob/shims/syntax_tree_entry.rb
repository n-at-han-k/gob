module SyntaxTree
  class Error < StandardError; end

  HANDLERS = {}
  HANDLERS.default = SyntaxTree

  DEFAULT_PRINT_WIDTH = 80

  def self.register_handler(extension, handler)
    HANDLERS[extension] = handler
  end

  def self.parse(source)
    Parser.new(source).parse
  end

  def self.read(filepath) = File.read(filepath)
end
