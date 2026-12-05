# frozen_string_literal: true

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
    @nodes.map do |node|
      symbols_for(node)
    end
  end

  private

    def symbols_for(node)
      symbol = lambda do |n|
        case n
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
      end

      if node.child_nodes
        [symbol.call(node), symbols_for(node.child_nodes)]
      else
        [symbol.call(node)]
      end
    end
end
