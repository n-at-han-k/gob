require "fileutils"
require "json"
require "shellwords"
require "tmpdir"

namespace :build do
  namespace :mruby do
    ROOT = File.expand_path(__dir__)
    OUT = File.join(ROOT, "out")

    def nix_fetch(ref)
      json = `nix flake prefetch #{ref.shellescape} --json`.strip
      abort "nix flake prefetch #{ref} failed" unless $?.success?
      JSON.parse(json).fetch("storePath")
    end

    def replace_dir(dest, src)
      FileUtils.rm_rf(dest)
      FileUtils.cp_r(src, dest)
      FileUtils.chmod_R("u+w", dest)
    end

    def fetched?(dest)
      Dir.exist?(dest) && !Dir.empty?(dest)
    end

    desc "Fetch Prism's Ruby source from the published gem"
    task :"prism-src" do
      FileUtils.mkdir_p(OUT)
      dest = File.join(OUT, "prism-src")
      unless fetched?(dest)
        FileUtils.mkdir_p(dest)
        Dir.mktmpdir do |tmp|
          gem_file = File.join(tmp, "prism.gem")
          sh "curl", "-fsSL", "-o", gem_file, "https://rubygems.org/downloads/prism-2.1.0.gem"
          sh "tar", "xf", gem_file, "data.tar.gz", chdir: tmp
          sh "tar", "xzf", File.join(tmp, "data.tar.gz"), "-C", dest
        end
      end
    end

    desc "Build the mruby-prism gem"
    task :"mruby-prism" => :"prism-src" do
      dest = File.join(OUT, "mruby-prism")
      replace_dir(dest, File.join(ROOT, "mrbgems", "mruby-prism"))
      sh "ruby", File.join(ROOT, "lib", "prism.rb"), File.join(OUT, "prism-src"), dest
    end

    desc "Fetch mruby source"
    task :"mruby-src" do
      FileUtils.mkdir_p(OUT)
      dest = File.join(OUT, "mruby-src")
      replace_dir(dest, nix_fetch("git+https://github.com/mruby/mruby?rev=6973b22885b1d76868832d4a1c83fca5304af3b6&submodules=1")) unless fetched?(dest)
    end

    desc "Fetch go-mruby-pure"
    task :"go-mruby-pure" do
      FileUtils.mkdir_p(OUT)
      dest = File.join(OUT, "go-mruby-pure")
      replace_dir(dest, nix_fetch("github:dewasm/go-mruby-pure")) unless fetched?(dest)
    end

    desc "Fetch syntax_tree source"
    task :"syntax-tree-src" do
      FileUtils.mkdir_p(OUT)
      dest = File.join(OUT, "syntax-tree-src")
      replace_dir(dest, nix_fetch("github:ruby-syntax-tree/syntax_tree/v6.3.0")) unless fetched?(dest)
    end

    desc "Fetch prettier_print source"
    task :"prettier-print-src" do
      FileUtils.mkdir_p(OUT)
      dest = File.join(OUT, "prettier-print-src")
      replace_dir(dest, nix_fetch("github:ruby-syntax-tree/prettier_print/v1.2.1")) unless fetched?(dest)
    end

    desc "Build native mruby"
    task :native => [:"mruby-prism", :"mruby-src", :"syntax-tree-src", :"prettier-print-src"] do
      build_dir = File.join(OUT, "build-native")
      FileUtils.rm_rf(build_dir)
      Dir.chdir(File.join(OUT, "mruby-src")) do
        sh({
          "LD" => ENV.fetch("CC", "cc"),
          "MRUBY_CONFIG" => File.join(ROOT, "build_config", "native.rb"),
          "MRUBY_BUILD_DIR" => build_dir
        }, "rake")
      end

      dest = File.join(OUT, "mruby-native")
      FileUtils.rm_rf(dest)
      %w[bin lib include].each do |sub|
        FileUtils.mkdir_p(File.join(dest, sub))
        Dir[File.join(build_dir, "host", sub, "*")].each do |f|
          FileUtils.cp_r(f, File.join(dest, sub))
        end
      end
    end

    desc "Build mruby wasm"
    task :wasm => [:"mruby-prism", :"mruby-src", :"go-mruby-pure", :"syntax-tree-src", :"prettier-print-src"] do
      build_dir = File.join(OUT, "build-wasm")
      FileUtils.rm_rf(build_dir)
      zig_cache = File.join(OUT, "zig-cache")
      FileUtils.mkdir_p("#{zig_cache}/global")
      FileUtils.mkdir_p("#{zig_cache}/local")

      Dir.chdir(File.join(OUT, "mruby-src")) do
        sh({
          "LD" => ENV.fetch("CC", "cc"),
          "MRUBY_CONFIG" => File.join(ROOT, "build_config", "wasm.rb"),
          "MRUBY_BUILD_DIR" => build_dir,
          "OPT" => "-O2",
          "ZIG_GLOBAL_CACHE_DIR" => "#{zig_cache}/global",
          "ZIG_LOCAL_CACHE_DIR" => "#{zig_cache}/local"
        }, "rake")
      end

      gmp = File.join(OUT, "go-mruby-pure")
      shim_c = File.join(OUT, "shim.c")
      body = File.read("#{gmp}/wasm/src/shim.c")
        .sub("mrb_bint_size(mrb, v)", "mrb_bint_abs_bytes(v)")
        .sub("#include <mruby/hash.h>", "#include <mruby/hash.h>\n#include <mruby/irep.h>")
      body += "\n" + File.read(File.join(ROOT, "src", "bytecode_loader.c"))
      File.write(shim_c, body)

      shim_o = File.join(OUT, "shim.o")
      sh "#{gmp}/tools/mruby-cc.sh", "-c", "-o", shim_o, shim_c,
        "-DMRB_INT32", "-DMRB_WORD_BOXING", "-DMRB_UTF8_STRING", "-DMRB_USE_DEBUG_HOOK",
        "-DMRC_DEBUG", "-DMRB_USE_BIGINT",
        "-I", File.join(build_dir, "wasm32-wasi", "include")

      rt_c = `zig env`[/\.lib_dir = "(.*)",/, 1] + "/libc/wasi/libc-top-half/musl/src/setjmp/wasm32/rt.c"
      rt_o = File.join(OUT, "rt.o")
      sh "#{gmp}/tools/mruby-cc.sh", "-c", "-o", rt_o, rt_c

      dest = File.join(OUT, "mruby-wasm")
      FileUtils.rm_rf(dest)
      FileUtils.mkdir_p(File.join(dest, "bin"))
      sh "zig", "cc", "-target", "wasm32-wasi", "-mexec-model=reactor",
        "-Wl,--strip-debug", "-Wl,-z,stack-size=1048576",
        "-o", File.join(dest, "mruby.wasm"),
        shim_o, rt_o, File.join(build_dir, "wasm32-wasi", "lib", "libmruby.a")
      FileUtils.cp(File.join(build_dir, "host", "bin", "mrbc"), File.join(dest, "bin", "mrbc"))
    end

    desc "Translate mruby.wasm to Go"
    task :dewasm => :wasm do
      dest = File.join(OUT, "mruby-dewasm")
      replace_dir(dest, File.join(OUT, "go-mruby-pure"))

      FileUtils.mkdir_p(File.join(dest, "mrubyvm"))
      sh "dewasm", File.join(OUT, "mruby-wasm", "mruby.wasm"),
        "--target", "go", "--mode", "library", "--module-name", "Mrubyvm",
        "--data-file", File.join(dest, "mrubyvm", "mruby_gen.dat"),
        "-o", File.join(dest, "mrubyvm", "mruby_gen.go")
      sh "gofmt", "-w", File.join(dest, "mrubyvm", "mruby_gen.go")

      FileUtils.cp(File.join(ROOT, "loadirep", "host.go"), File.join(dest, "mrubyvm", "host.go"))
      FileUtils.cp(File.join(ROOT, "loadirep", "loadirep_mrubyvm.go"), File.join(dest, "mrubyvm", "loadirep.go"))
      FileUtils.cp(File.join(ROOT, "loadirep", "loadirep_mruby.go"), File.join(dest, "loadirep.go"))
    end
  end
end
