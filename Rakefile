require "rake"
require "fileutils"

load File.expand_path("mruby/build.rake", __dir__)

desc "Default: hello"
task default: [:hello]

namespace :test do
  desc "Run transpilation case tests"
  task :transpilation do
    sh "bin/test"
  end

  desc "Run syntax unit tests"
  task :syntax do
    sh "bundle exec ruby -Ilib test/syntax/run.rb"
  end

  desc "Run the cops over test/cases, which is already in house style"
  task :format do
    sh "bundle exec ruby -Ilib -Itest test/format_check_test.rb"
  end

  desc "Run the cop unit tests"
  task :rules do
    sh "bundle exec ruby -Ilib -Itest test/validation_rules_test.rb"
  end
end

desc "test"
task :test => ["test:transpilation", "test:syntax", "test:rules", "test:format"]

BUILD_DIR = "build"

desc "Build gob binary"
task :build => "build:gob"

namespace :build do
  desc "Assemble build/ with everything go build needs, without compiling"
  task :"gob:assemble" => ["build:mruby:dewasm", "build:mruby:native"] do
    FileUtils.rm_rf(BUILD_DIR)
    FileUtils.mkdir_p(BUILD_DIR)

    FileUtils.cp_r("mruby/out/mruby-dewasm", "#{BUILD_DIR}/go-mruby-pure")

    shims = "lib/build_shims"
    st = "mruby/out/syntax-tree-src/lib/syntax_tree"
    pp = "mruby/out/prettier-print-src/lib"

    bundle_files = [
      "#{shims}/ripper_order.rb",
      "#{pp}/prettier_print.rb",
      "#{pp}/prettier_print/single_line.rb",
      "#{st}/node.rb",
      "#{st}/basic_visitor.rb",
      "#{st}/visitor.rb",
      "#{st}/parser.rb",
      "#{shims}/syntax_tree_entry.rb",
      "lib/syntax_tree/go.rb",
      "lib/syntax_tree/go/node.rb",
      "lib/syntax_tree/go/nodes.rb",
      "lib/syntax_tree/go/visitor.rb",
      "lib/syntax_tree/go/format.rb",
      "lib/syntax_tree/go/pretty_print_visitor.rb",
      "lib/syntax_tree/go/match_visitor.rb",
      "lib/gob/version.rb",
      "lib/gob/ruby_parser.rb",
      "lib/gob/transpilation/context.rb",
      "lib/gob/transpilation/runner.rb",
      "lib/gob/go/printer.rb",
      "#{shims}/gob_entry.rb"
    ]

    missing = bundle_files.reject { |f| File.file?(f) }
    abort "missing:\n  #{missing.join("\n  ")}" unless missing.empty?

    skip = /\A\s*(require|require_relative)\s|\A\s*autoload\s|\A\s*private_constant/
    bundle_rb = "#{BUILD_DIR}/bundle.rb"
    File.open(bundle_rb, "wb") do |io|
      bundle_files.each do |f|
        File.binread(f).each_line { |line| io.write(line) unless line =~ skip }
      end
    end

    sh "mruby/out/mruby-native/bin/mrbc", "-o", "#{BUILD_DIR}/bundle.mrb", bundle_rb

    FileUtils.cp(Dir["cmd/*.go"], BUILD_DIR)
    FileUtils.cp("cmd/gobby.txt", "#{BUILD_DIR}/gobby.txt")
    FileUtils.cp("go.mod", "#{BUILD_DIR}/go.mod")
    FileUtils.cp("go.sum", "#{BUILD_DIR}/go.sum")
    FileUtils.cp("LICENSE", "#{BUILD_DIR}/LICENSE") if File.exist?("LICENSE")
    FileUtils.cp("README.md", "#{BUILD_DIR}/README.md") if File.exist?("README.md")
  end

  desc "Build gob binary"
  task :gob => [:"gob:assemble"] do
    cd BUILD_DIR do
      sh({ "CGO_ENABLED" => "0" }, "go build -o ./gob .")
    end
  end
end
