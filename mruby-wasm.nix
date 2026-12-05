# mruby compiled to wasm32-wasi (zig). The wasm is the portable artifact
# that gets translated to pure Go by dewasm.
{ pkgs, mruby-src, go-mruby-pure, prism, src }:

pkgs.stdenv.mkDerivation {
  pname = "mruby-wasm";
  version = "unstable";
  src = mruby-src;

  # zig 0.16, not the default 0.17: compiling zig's own setjmp/longjmp
  # runtime (rt.c) with 0.17 leaves __c_longjmp undefined, so every mruby
  # object that can raise fails to link against the wasm
  # exception-handling tag. 0.16 defines it.
  nativeBuildInputs = [ pkgs.ruby pkgs.rake pkgs.zig_0_16 ];

  dontConfigure = true;

  GO_MRUBY_PURE = go-mruby-pure;
  PRISM = prism;
  SRC = src;

  buildPhase = ''
    runHook preBuild

    # Generate Prism's Ruby library (templates -> lib/prism).
    cp -r "$PRISM" /tmp/prism-src
    chmod -R u+w /tmp/prism-src
    (cd /tmp/prism-src && ruby templates/template.rb)

    # Build the mruby-prism gem with Prism's Ruby lib compiled in.
    cp -r "$SRC/nix/mruby-wasm/mruby-prism" /tmp/mruby-prism
    chmod -R u+w /tmp/mruby-prism
    ruby "$SRC/nix/mruby-wasm/prism-mrblib.rb" /tmp/prism-src/lib /tmp/mruby-prism
    export MRUBY_PRISM_GEM=/tmp/mruby-prism

    # Scan embedded Ruby sources and emit the stripped mruby gem config.
    ruby "$SRC/nix/mruby-wasm/scan_mruby_symbols.rb" \
      --prism-lib /tmp/prism-src \
      --emit-gems /tmp/gems.rb
    export GEMS=/tmp/gems.rb

    # A host build for mrbc alone, then the cross build.
    cat > /tmp/wasm_build_config.rb <<RUBY
    MRuby::Lockfile.disable

    MRuby::Build.new do |conf|
      conf.toolchain
      conf.build_mrbc_exec
      conf.disable_libmruby
    end

    MRuby::CrossBuild.new('wasm32-wasi') do |conf|
      tools = File.join(ENV.fetch('GO_MRUBY_PURE'), 'tools')
      conf.cc.command = File.join(tools, 'mruby-cc.sh')
      conf.linker.command = File.join(tools, 'mruby-cc.sh')
      conf.archiver.command = File.join(tools, 'mruby-ar.sh')
      conf.archiver.archive_options = 'rcs "%{outfile}" %{objs}'
      conf.exts.executable = '.wasm'

      %w[MRB_INT32 MRB_WORD_BOXING MRB_UTF8_STRING MRB_USE_DEBUG_HOOK]
        .each { |d| conf.cc.defines << d }

      instance_eval(File.read(ENV.fetch('GEMS')))

      conf.gem File.join(ENV.fetch('GO_MRUBY_PURE'), 'wasm', 'mruby-wasi-puts')
    end.instance_eval do
      shim_obj = File.join(build_dir, 'shim.o')
      file shim_obj => [ENV.fetch('SHIM_SRC'), MRUBY_CONFIG, libmruby_static] do
        cc.run(shim_obj, ENV.fetch('SHIM_SRC'), %w[MRB_USE_BIGINT],
               [File.join(build_dir, 'include')])
      end
      task :all => shim_obj
    end
    RUBY

    # zig insists on a writable cache.
    export ZIG_GLOBAL_CACHE_DIR="$TMPDIR/zig-cache"
    export ZIG_LOCAL_CACHE_DIR="$TMPDIR/zig-cache-local"
    mkdir -p "$ZIG_GLOBAL_CACHE_DIR" "$ZIG_LOCAL_CACHE_DIR"

    # Nix's stdenv sets LD=ld, and mruby's build uses $LD as the link
    # command for the host mrbc; bare ld links without libc.
    export LD="$CC"

    # go-mruby-pure's guest ABI shim (patched for this mruby revision).
    cp "$GO_MRUBY_PURE/wasm/src/shim.c" shim.c
    chmod u+w shim.c
    substituteInPlace shim.c \
      --replace-fail 'mrb_bint_size(mrb, v)' 'mrb_bint_abs_bytes(v)'
    substituteInPlace shim.c \
      --replace-fail '#include <mruby/hash.h>' \
        '#include <mruby/hash.h>
#include <mruby/irep.h>'
    cat "$SRC/nix/mruby-wasm/shim-irep.c" >> shim.c
    export SHIM_SRC="$PWD/shim.c"

    export MRUBY_CONFIG=/tmp/wasm_build_config.rb
    export MRUBY_BUILD_DIR="$PWD/build-wasm"
    export OPT=-O2

    rake

    # setjmp/longjmp lowers onto the wasm exception-handling proposal.
    rt_c="$(zig env | sed -n 's/.*\.lib_dir = "\(.*\)",/\1/p')/libc/wasi/libc-top-half/musl/src/setjmp/wasm32/rt.c"
    test -f "$rt_c" || { echo "rt.c not found at $rt_c" >&2; exit 1; }
    "$GO_MRUBY_PURE/tools/mruby-cc.sh" -c -o rt.o "$rt_c"

    zig cc -target wasm32-wasi -mexec-model=reactor \
      -Wl,--strip-debug -Wl,-z,stack-size=1048576 \
      -o mruby.wasm \
      build-wasm/wasm32-wasi/shim.o rt.o \
      build-wasm/wasm32-wasi/lib/libmruby.a

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    cp mruby.wasm $out/
    cp build-wasm/host/bin/mrbc $out/bin/
    runHook postInstall
  '';
}
