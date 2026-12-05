require "syntax_tree"
require "set"

class SymbolScanner
  def self.for(file)
    new(file).scan
  end

  def initialize(file_path)
    @nodes = SyntaxTree.parse(File.read(file_path))
  end

  def scan
    constants = Set.new
    calls = Set.new
    walk(@nodes, constants, calls)
    [constants, calls]
  end

  private

    def walk(node, constants, calls)
      return unless node.is_a?(SyntaxTree::Node)

      case node
      in SyntaxTree::VarRef[value: SyntaxTree::Const[value: name]]
        constants << name
      in SyntaxTree::ConstPathRef[constant: SyntaxTree::Const[value: name]]
        constants << name
      in SyntaxTree::CallNode[message: { value: name }]
        calls << name
      in SyntaxTree::VCall[value: { value: name }]
        calls << name
      in SyntaxTree::Command[message: { value: name }]
        calls << name
      else
        nil
      end

      node.child_nodes.each { |child| walk(child, constants, calls) }
    end
end
