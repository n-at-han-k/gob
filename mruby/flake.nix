{
  description = "mruby";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";

    dewasm-src = {
      url = "github:dewasm/dewasm/c89662a8904df918477d680903141d5086f0e39c";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, flake-utils, dewasm-src }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };

        dewasm = pkgs.rustPlatform.buildRustPackage {
          pname = "dewasm";
          version = "0.1.0";
          src = dewasm-src;
          cargoLock.lockFile = "${dewasm-src}/Cargo.lock";
          cargoBuildFlags = [ "-p" "dewasm" ];
          doCheck = false;
        };

        buildTask = { name, task ? name }:
          pkgs.stdenv.mkDerivation {
            pname = name;
            version = "unstable";
            src = ../.;

            nativeBuildInputs = [ pkgs.ruby pkgs.rake pkgs.bison pkgs.zig_0_16 pkgs.go dewasm ];

            buildPhase = ''
              runHook preBuild
              cd mruby
              rake build:${task}
              runHook postBuild
            '';

            installPhase = ''
              runHook preInstall
              cp -r out/${name} $out
              runHook postInstall
            '';
          };
      in
      {
        packages = {
          inherit dewasm;
          "prism-src" = buildTask { name = "prism-src"; };
          "mruby-prism" = buildTask { name = "mruby-prism"; };
          "mruby-src" = buildTask { name = "mruby-src"; };
          "go-mruby-pure" = buildTask { name = "go-mruby-pure"; };
          "syntax-tree-src" = buildTask { name = "syntax-tree-src"; };
          "prettier-print-src" = buildTask { name = "prettier-print-src"; };
          "mruby-native" = buildTask { name = "mruby-native"; task = "native"; };
          "mruby-wasm" = buildTask { name = "mruby-wasm"; task = "wasm"; };
          "mruby-dewasm" = buildTask { name = "mruby-dewasm"; task = "dewasm"; };

          default = self.packages.${system}."mruby-dewasm";
        };

        devShells.default = pkgs.mkShell {
          nativeBuildInputs = [ pkgs.pkg-config ];

          buildInputs = [
            pkgs.ruby
            pkgs.rake
            pkgs.bison
            pkgs.zig_0_16
            pkgs.go
            dewasm
          ];

          shellHook = /* bash */ ''
            export BUNDLE_GEMFILE="$PWD/Gemfile"
            export BUNDLE_FROZEN=false
          '';
        };
      });
}
