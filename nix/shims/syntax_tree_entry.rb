# What syntax_tree.rb would define, minus the autoloads for the parts not
# carried here (the formatter, YARV, the CLI, the translations).
module SyntaxTree
  class Error < StandardError; end

  # Per-extension handlers. gob registers itself for ".go" at load time.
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
