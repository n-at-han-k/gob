{
  description = "mruby";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";

    mruby-src = {
      url = "git+https://github.com/mruby/mruby?rev=6973b22885b1d76868832d4a1c83fca5304af3b6&submodules=1";
      flake = false;
    };
    go-mruby-pure = {
      url = "github:dewasm/go-mruby-pure";
      flake = false;
    };
    dewasm-src = {
      url = "github:dewasm/dewasm/c89662a8904df918477d680903141d5086f0e39c";
      flake = false;
    };
    prism = {
      url = "github:ruby/prism/v1.9.0";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, flake-utils, mruby-src, go-mruby-pure, dewasm-src, prism }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };
        src = ./..;

        dewasm = pkgs.rustPlatform.buildRustPackage {
          pname = "dewasm";
          version = "0.1.0";
          src = dewasm-src;
          cargoLock.lockFile = "${dewasm-src}/Cargo.lock";
          cargoBuildFlags = [ "-p" "dewasm" ];
          doCheck = false;
        };
      in
      {
        packages = {
          mruby-native = import ./native.nix {
            inherit pkgs mruby-src prism src;
          };

          mruby-wasm = import ./wasm.nix {
            inherit pkgs mruby-src go-mruby-pure prism src;
          };

          mruby-dewasm = pkgs.runCommand "mruby-dewasm" {
            nativeBuildInputs = [ dewasm pkgs.go ];
          } /* bash */ ''
            mkdir -p $out
            dewasm ${self.packages.${system}.mruby-wasm}/mruby.wasm \
              --target go --mode library --module-name Mrubyvm \
              --data-file $out/mruby_gen.dat -o $out/mruby_gen.go
            gofmt -w $out/mruby_gen.go
          '';

          default = self.packages.${system}.mruby-wasm;
        };

        devShells.default = pkgs.mkShell {
          nativeBuildInputs = [ pkgs.pkg-config ];

          buildInputs = [
            pkgs.ruby
            pkgs.bundix
          ];

          shellHook = /* bash */ ''
            export BUNDLE_GEMFILE="$PWD/Gemfile"
            export BUNDLE_FROZEN=false
          '';
        };
      });
}
