{ pkgs, mruby-src, prism, src }:

pkgs.stdenv.mkDerivation {
  pname = "mruby-native";
  version = "unstable";
  src = mruby-src;

  nativeBuildInputs = [ pkgs.ruby pkgs.rake pkgs.bison ];

  dontConfigure = true;

  buildPhase = ''
    runHook preBuild

    cp -r ${prism} /tmp/prism-src
    chmod -R u+w /tmp/prism-src
    (cd /tmp/prism-src && ruby templates/template.rb)

    cp -r ${src}/mruby/mrbgems/mruby-prism /tmp/mruby-prism
    chmod -R u+w /tmp/mruby-prism
    ruby ${src}/mruby/lib/prism.rb /tmp/prism-src /tmp/mruby-prism

    export LD="$CC"
    export MRUBY_CONFIG=${src}/mruby/build_config/native.rb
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
