# mruby -> wasm32-wasi -> Go.
#
# The interpreter this binary embeds is mruby compiled to wasm by zig and then
# translated to pure Go by dewasm, so the result links without cgo and cross
# compiles anywhere Go does. Nothing of mruby survives as C.
#
# go-mruby-pure's own two src/vm.c patches are not applied. Both are
# performance work on the shape of the generated Go -- the send tail split out
# of mrb_vm_exec, and the program counter cached in a local -- and
# vm-split.patch's header says a version bump needs the extraction redone
# against the new source rather than the patch rebased, which is borne out: 6
# of their 15 hunks no longer apply. Behaviour does not depend on either.
{ pkgs, mruby-src, go-mruby-pure, dewasm, gems, mrbgem }:

let
  # A plain cargo workspace; the binary lives in crates/dewasm.
  dewasmBin = pkgs.rustPlatform.buildRustPackage {
    pname = "dewasm";
    version = "0.1.0";
    src = dewasm;
    cargoLock.lockFile = "${dewasm}/Cargo.lock";
    cargoBuildFlags = [ "-p" "dewasm" ];
    # The workspace's tests want fixtures and a wasm toolchain.
    doCheck = false;
  };

  wasm = pkgs.stdenv.mkDerivation {
    pname = "mruby-wasm";
    version = "unstable";
    src = mruby-src;

    # zig 0.16, not the default 0.17: compiling zig's own setjmp/longjmp
    # runtime (rt.c) with 0.17 leaves __c_longjmp undefined, so every mruby
    # object that can raise fails to link against the wasm
    # exception-handling tag. 0.16 defines it.
    nativeBuildInputs = [ pkgs.ruby pkgs.zig_0_16 ];

    dontConfigure = true;

    GO_MRUBY_PURE = go-mruby-pure;
    MRUBY_PRISM_GEM = mrbgem;

    # A host build for mrbc alone, then the cross build.
    buildConfig = pkgs.writeText "wasm_build_config.rb" ''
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

        instance_eval(File.read('${gems}'))

        conf.gem File.join(ENV.fetch('GO_MRUBY_PURE'), 'wasm', 'mruby-wasi-puts')
      end.instance_eval do
        shim_obj = File.join(build_dir, 'shim.o')
        file shim_obj => [ENV.fetch('SHIM_SRC'), MRUBY_CONFIG, libmruby_static] do
          cc.run(shim_obj, ENV.fetch('SHIM_SRC'), %w[MRB_USE_BIGINT],
                 [File.join(build_dir, 'include')])
        end
        task :all => shim_obj
      end
    '';

    buildPhase = ''
      runHook preBuild

      # zig insists on a writable cache.
      export ZIG_GLOBAL_CACHE_DIR="$TMPDIR/zig-cache"
      export ZIG_LOCAL_CACHE_DIR="$TMPDIR/zig-cache-local"
      mkdir -p "$ZIG_GLOBAL_CACHE_DIR" "$ZIG_LOCAL_CACHE_DIR"

      # Nix's stdenv sets LD=ld, and mruby's build uses $LD as the link
      # command for the host mrbc; bare ld links without libc.
      export LD="$CC"

      # go-mruby-pure's guest ABI shim is written against mruby 4.0, where the
      # size of a Bignum's limb array was mrb_bint_size(mrb, v). On this
      # revision that accessor is mrb_bint_abs_bytes(v) -- the magnitude's
      # size in bytes, which is the bound the shim wants -- and it takes no
      # mrb_state.
      cp "$GO_MRUBY_PURE/wasm/src/shim.c" shim.c
      chmod u+w shim.c
      substituteInPlace shim.c \
        --replace-fail 'mrb_bint_size(mrb, v)' 'mrb_bint_abs_bytes(v)'
      # dm_load_irep: the shim exports no way to run precompiled bytecode,
      # only dm_eval on source. Appended rather than patched in, so it is
      # plain C in its own file.
      substituteInPlace shim.c \
        --replace-fail '#include <mruby/hash.h>' \
          '#include <mruby/hash.h>
#include <mruby/irep.h>'
      cat ${./shim-irep.c} >> shim.c

      export SHIM_SRC="$PWD/shim.c"

      export MRUBY_CONFIG="$buildConfig"
      export MRUBY_BUILD_DIR="$PWD/build-wasm"
      export OPT=-O2

      rake

      # setjmp/longjmp lowers onto the wasm exception-handling proposal, and
      # its runtime support is one file in zig's bundled wasi libc.
      rt_c="$(zig env | sed -n 's/.*\.lib_dir = "\(.*\)",/\1/p')/libc/wasi/libc-top-half/musl/src/setjmp/wasm32/rt.c"
      test -f "$rt_c" || { echo "rt.c not found at $rt_c" >&2; exit 1; }
      "$GO_MRUBY_PURE/tools/mruby-cc.sh" -c -o rt.o "$rt_c"

      # A reactor leaves the instance alive for the host to call into, which
      # is what the shim's ABI expects.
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
      # The compiler this build made for itself, kept so the bundle can be
      # turned into bytecode by exactly the mrbc that matches this VM.
      cp build-wasm/host/bin/mrbc $out/bin/
      runHook postInstall
    '';
  };

  # The transpiler as bytecode rather than source.
  #
  # Compiling 2.2 MB of Ruby is most of the startup -- measured at 0.53 s in
  # the pure-Go build against 9 ms to start the VM itself -- and none of it
  # has to happen at run time. mrbc does it once, here.
  #
  # The mrbc is the one the wasm build produced for its own mrblib, so the
  # bytecode matches this VM's configuration rather than the host's.
  bytecode = source: pkgs.runCommand "gob-bytecode" { } ''
    mkdir -p $out
    ${wasm}/bin/mrbc -o $out/bundle.mrb ${source}/bundle.rb
    ls -l $out/bundle.mrb
  '';

in
{
  inherit wasm bytecode;
  dewasm = dewasmBin;

  # The generated Go package. Copy into internal/mrubyvm to refresh what the
  # repo carries.
  mrubyvm = pkgs.runCommand "mrubyvm-gen"
    {
      nativeBuildInputs = [ dewasmBin pkgs.go ];
    } ''
      mkdir -p $out
      dewasm ${wasm}/mruby.wasm \
        --target go --mode library --module-name Mrubyvm \
        --data-file $out/mruby_gen.dat -o $out/mruby_gen.go
      gofmt -w $out/mruby_gen.go
    '';
}
