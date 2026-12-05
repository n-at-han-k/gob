require "syntax_tree"

class SymbolScanner
  def initialize(file_path)
    @file = File.read(file_path)
    @nodes = SyntaxTree.parse(@file)
  end

  def self.for(file)
    new(file).symbols.compact
  end

  def symbols
    symbols_for(@nodes)
  end

  private

    def symbols_for(node)
      return [] unless node.is_a?(SyntaxTree::Node)

      symbol =
        case node
        in SyntaxTree::VarRef[value: SyntaxTree::Const[value: name]]
          name
        in SyntaxTree::ConstPathRef[constant: SyntaxTree::Const[value: name]]
          name
        in SyntaxTree::CallNode[message: { value: name }]
          name
        in SyntaxTree::VCall[value: { value: name }]
          name
        in SyntaxTree::Command[message: { value: name }]
          name
        else
          nil
        end

      [symbol] + node.child_nodes.flat_map { |child| symbols_for(child) }
    end
end
