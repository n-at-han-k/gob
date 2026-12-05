# The mruby wasm translated to pure Go by dewasm.
# Output is a directory containing mruby_gen.go and mruby_gen.dat,
# output lives in mruby/mruby-dewasm/.
{ pkgs, dewasm, mrubyWasm }:

let
  # dewasm is a plain cargo workspace; the binary lives in crates/dewasm.
  dewasmBin = pkgs.rustPlatform.buildRustPackage {
    pname = "dewasm";
    version = "0.1.0";
    src = dewasm;
    cargoLock.lockFile = "${dewasm}/Cargo.lock";
    cargoBuildFlags = [ "-p" "dewasm" ];
    doCheck = false;
  };
in
pkgs.runCommand "mruby-dewasm"
  {
    nativeBuildInputs = [ dewasmBin pkgs.go ];
  }
  ''
    mkdir -p $out
    dewasm ${mrubyWasm}/mruby.wasm \
      --target go --mode library --module-name Mrubyvm \
      --data-file $out/mruby_gen.dat -o $out/mruby_gen.go
    gofmt -w $out/mruby_gen.go
  ''
