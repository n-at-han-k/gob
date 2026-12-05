{ pkgs, mruby-src, go-mruby-pure, prism, src }:

pkgs.stdenv.mkDerivation {
  pname = "mruby-wasm";
  version = "unstable";
  src = mruby-src;

  nativeBuildInputs = [ pkgs.ruby pkgs.rake pkgs.zig_0_16 ];

  dontConfigure = true;

  buildPhase = ''
    runHook preBuild

    cp -r ${prism} /tmp/prism-src
    chmod -R u+w /tmp/prism-src
    (cd /tmp/prism-src && ruby templates/template.rb)

    cp -r ${src}/mruby/mrbgems/mruby-prism /tmp/mruby-prism
    chmod -R u+w /tmp/mruby-prism
    ruby ${src}/mruby/lib/prism.rb /tmp/prism-src /tmp/mruby-prism

    cp ${src}/mruby/build_config/wasm.rb wasm_build_config.rb
    substituteInPlace wasm_build_config.rb \
      --replace-fail '@go-mruby-pure@' '${go-mruby-pure}'
    export MRUBY_CONFIG="$PWD/wasm_build_config.rb"

    export ZIG_GLOBAL_CACHE_DIR="$TMPDIR/zig-cache"
    export ZIG_LOCAL_CACHE_DIR="$TMPDIR/zig-cache-local"
    mkdir -p "$ZIG_GLOBAL_CACHE_DIR" "$ZIG_LOCAL_CACHE_DIR"

    export LD="$CC"

    export MRUBY_BUILD_DIR="$PWD/build-wasm"
    export OPT=-O2

    rake

    cp ${go-mruby-pure}/wasm/src/shim.c shim.c
    chmod u+w shim.c
    substituteInPlace shim.c \
      --replace-fail 'mrb_bint_size(mrb, v)' 'mrb_bint_abs_bytes(v)'
    substituteInPlace shim.c \
      --replace-fail '#include <mruby/hash.h>' \
        '#include <mruby/hash.h>
#include <mruby/irep.h>'
    cat ${src}/mruby/src/bytecode_loader.c >> shim.c

    ${go-mruby-pure}/tools/mruby-cc.sh -c -o shim.o shim.c \
      -DMRB_INT32 -DMRB_WORD_BOXING -DMRB_UTF8_STRING -DMRB_USE_DEBUG_HOOK \
      -DMRC_DEBUG -DMRB_USE_BIGINT \
      -I build-wasm/wasm32-wasi/include

    rt_c="$(zig env | sed -n 's/.*\.lib_dir = "\(.*\)",/\1/p')/libc/wasi/libc-top-half/musl/src/setjmp/wasm32/rt.c"
    ${go-mruby-pure}/tools/mruby-cc.sh -c -o rt.o "$rt_c"

    zig cc -target wasm32-wasi -mexec-model=reactor \
      -Wl,--strip-debug -Wl,-z,stack-size=1048576 \
      -o mruby.wasm \
      shim.o rt.o \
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
