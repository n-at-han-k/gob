module Gob
  module Transpilation
    class Context
      class << self
        def global_from_sources(sources)
          self.global = {
            uppercase_constants: sources.flat_map { |source|
              Gob::RubyParser.parse(source).statements.body.flat_map { |node|
                case node
                in SyntaxTree::ModuleDeclaration[bodystmt: SyntaxTree::BodyStmt[statements: SyntaxTree::Statements[body: body]]]
                  body
                else
                  [node]
                end
              }.filter_map { |node|
                case node
                in SyntaxTree::Assign[target: SyntaxTree::VarField[value: SyntaxTree::Const[value: name]]]
                  name
                else
                  nil
                end
              }
            }.uniq
          }
        end
      end
    end
  end

  def self.load_globals(siblings)
    Transpilation::Context.global_from_sources(siblings)
    nil
  end

  def self.transpile(source)
    Transpilation::Runner.new.call(RubyParser.parse(source))
  end

  def self.transpile_to_go(source)
    Go::Printer.print(transpile(source))
  end
end
