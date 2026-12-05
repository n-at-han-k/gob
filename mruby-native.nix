# Native (host) mruby build with the same gem set as the embedded VM.
# Produces mrbc (and the host mruby tools) for the configured gems.
{ pkgs, mruby-src, prism, src }:

pkgs.stdenv.mkDerivation {
  pname = "mruby-native";
  version = "unstable";
  src = mruby-src;

  nativeBuildInputs = [ pkgs.ruby pkgs.rake pkgs.bison ];

  dontConfigure = true;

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

    export PRISM_LIB=/tmp/prism-src
    export MRUBY_SRC="$PWD"
    export MRUBY_CONFIG="$SRC/nix/mruby-native/build_config.rb"
    export MRUBY_BUILD_DIR="$PWD/build-native"
    rake

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin $out/lib $out/include
    cp -r build-native/host/bin/* $out/bin/ 2>/dev/null || true
    cp -r build-native/host/lib/* $out/lib/ 2>/dev/null || true
    cp -r build-native/host/include/* $out/include/ 2>/dev/null || true
    runHook postInstall
  '';
}
