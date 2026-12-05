require "syntax_tree"
require "set"

module GemDefinitions
  SYM = /\bMRB_SYM(_[BQE])?\(([A-Za-z_][A-Za-z_0-9]*)\)/
  OPSYM = /\bMRB_OPSYM\(([A-Za-z_][A-Za-z_0-9]*)\)/
  DEFINE_CALL = /\bmrb_define_[a-z_]+\(((?:[^()]|\([^()]*\))*)\)/m
  QUOTED = /"((?:[^"\\]|\\.)*)"/

  SUFFIX = { "_B" => "!", "_Q" => "?", "_E" => "=" }

  def self.operator_table(mruby_src)
    text = File.read(File.join(mruby_src, "lib", "mruby", "presym.rb"))
    body = text[/OPERATORS\s*=\s*\{(.*?)\}\.freeze/m, 1]
    table = {}
    body.scan(/"([^"]+)"\s*=>\s*"([^"]+)"/) { |op, name| table[name] = op }
    table
  end

  def self.core(mruby_src, operators)
    scan(Dir["#{mruby_src}/src/**/*.c"], Dir["#{mruby_src}/mrblib/**/*.rb"], operators)
  end

  def self.for_gem(dir, operators)
    scan(Dir["#{dir}/**/*.c"].reject { |f| f.include?("/test/") }, Dir["#{dir}/mrblib/**/*.rb"], operators)
  end

  def self.scan(c_files, rb_files, operators)
    names = Set.new

    c_files.each do |f|
      source = File.binread(f)
      source.scan(SYM) { |suffix, name| names << "#{name}#{SUFFIX[suffix]}" }
      source.scan(OPSYM) { |name| names << operators.fetch(name, name) }
      source.scan(DEFINE_CALL) { |args| args[0].scan(QUOTED) { |s| names << s[0] } }
    end

    rb_files.each do |f|
      begin
        walk(SyntaxTree.parse(File.read(f)), names)
      rescue SyntaxTree::Parser::ParseError => e
        warn "gem_definitions: #{f}: #{e.message}"
      end
    end

    names
  end

  def self.walk(node, names)
    return unless node.is_a?(SyntaxTree::Node)

    case node
    when SyntaxTree::DefNode
      names << node.name.value
    when SyntaxTree::ClassDeclaration, SyntaxTree::ModuleDeclaration
      names << node.constant.constant.value
    end

    node.child_nodes.each { |child| walk(child, names) }
  end
end
