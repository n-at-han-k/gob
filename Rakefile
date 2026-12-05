require "rake"
require "fileutils"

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

namespace :build do
  desc "Build prism source"
  task :prism do
    sh "nix build .#prism-src --out-link /tmp/prism-src-result"
    rm_rf "mruby/build/prism-src"
    mkdir_p "mruby/build"
    cp_r "/tmp/prism-src-result/.", "mruby/build/prism-src"
  end

  namespace :mruby do
    desc "Build native mruby"
    task :native do
      sh "nix build .#mruby-native"
    end

    desc "Build mruby wasm"
    task :wasm do
      sh "nix build .#mruby-wasm"
    end

    desc "Build dewasm'd mruby Go source"
    task :dewasm do
      sh "nix build .#mruby-dewasm"
    end
  end

  desc "Build gob binary"
  task :gob do
    sh "nix build .#gob-binary"
  end
end
