{ pkgs, mruby-src, go-mruby-pure, prism, src }:

pkgs.stdenv.mkDerivation {
  pname = "mruby-wasm";
  version = "unstable";
  src = mruby-src;

  nativeBuildInputs = [ pkgs.ruby pkgs.rake pkgs.zig_0_16 ];

  dontConfigure = true;

  GO_MRUBY_PURE = go-mruby-pure;
  PRISM = prism;
  SRC = src;

  buildPhase = /* bash */ ''
    runHook preBuild

    # Generate Prism's Ruby library (templates -> lib/prism).
    cp -r "$PRISM" /tmp/prism-src
    chmod -R u+w /tmp/prism-src
    (cd /tmp/prism-src && ruby templates/template.rb)

    # Build the mruby-prism gem with Prism's Ruby lib compiled in.
    cp -r "$SRC/mruby/mrbgems/mruby-prism" /tmp/mruby-prism
    chmod -R u+w /tmp/mruby-prism
    ruby "$SRC/mruby/mruby-wasm/prism-mrblib.rb" /tmp/prism-src/lib /tmp/mruby-prism
    export MRUBY_PRISM_GEM=/tmp/mruby-prism

    export PRISM_LIB=/tmp/prism-src
    export MRUBY_SRC="$PWD"
    export MRUBY_CONFIG="$SRC/mruby/build_config/wasm.rb"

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
    cat "$SRC/mruby/src/bytecode_loader.c" >> shim.c
    export SHIM_SRC="$PWD/shim.c"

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

  installPhase = /* bash */''
    runHook preInstall
    mkdir -p $out/bin
    cp mruby.wasm $out/
    cp build-wasm/host/bin/mrbc $out/bin/
    runHook postInstall
  '';
}
