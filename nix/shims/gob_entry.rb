# Gob.transpile / Gob.transpile_to_go, as lib/gob.rb defines them, with two
# differences.
#
# The validation pass is gone: `check:` there loads rubocop, which is a
# harness this binary does not carry.
#
# And nothing here touches a file. lib/gob.rb takes a path and
# Transpilation::Context.global_for globs the sibling .gob files, reads them
# and collects the constants they declare -- real filesystem work, and this
# interpreter has no File or Dir, because mruby-io and mruby-dir cannot build
# for wasm32-wasi. So the Ruby side takes the sources it needs as strings and
# the cobra command does the globbing and reading. Everything crossing this
# boundary is a String.
module Gob
  module Transpilation
    class Context
      class << self
        # What global_for does, given the sources instead of the directory.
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

  # Parse the sources of the .gob files in a directory once and keep the
  # constants they declare. Every file in that directory then transpiles
  # against the same table, so the neighbours are parsed once per directory
  # rather than once per file -- in a directory of n files that is n parses
  # instead of n squared.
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
