{ ... }:
{
  partitionedAttrs = {
    packages = "mruby";
    devShells = "mruby";
  };

  partitions.mruby.extraInputsFlake = ./.;

  partitions.mruby.module = { inputs, ... }: {
    perSystem = { pkgs, ... }:
      let
        dewasm = pkgs.rustPlatform.buildRustPackage {
          pname = "dewasm";
          version = "0.1.0";
          src = inputs.dewasm-src;
          cargoLock.lockFile = "${inputs.dewasm-src}/Cargo.lock";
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
              export HOME=$TMPDIR
              rake build:mruby:${task}
              runHook postBuild
            '';

            installPhase = ''
              runHook preInstall
              cp -r mruby/out/${name} $out
              runHook postInstall
            '';
          };
      in
      {
        packages = {
          inherit dewasm;
          syntax_tree-src = pkgs.runCommand "syntax_tree-src" { } "cp -r ${inputs.syntax_tree} $out";
          prettier_print-src = pkgs.runCommand "prettier_print-src" { } "cp -r ${inputs.prettier_print} $out";

          prism-src = buildTask { name = "prism-src"; task = "prism-src"; };
          mruby-prism = buildTask { name = "mruby-prism"; task = "mruby-prism"; };
          mruby-src = buildTask { name = "mruby-src"; task = "mruby-src"; };
          go-mruby-pure = buildTask { name = "go-mruby-pure"; task = "go-mruby-pure"; };
          syntax-tree-src = buildTask { name = "syntax-tree-src"; task = "syntax-tree-src"; };
          prettier-print-src = buildTask { name = "prettier-print-src"; task = "prettier-print-src"; };
          mruby-native = buildTask { name = "mruby-native"; task = "native"; };
          mruby-wasm = buildTask { name = "mruby-wasm"; task = "wasm"; };
          mruby-dewasm = buildTask { name = "mruby-dewasm"; task = "dewasm"; };

          default = buildTask { name = "mruby-dewasm"; task = "dewasm"; };
        };

        devShells = {
          default = pkgs.mkShell {
            nativeBuildInputs = [ pkgs.pkg-config ];

            buildInputs = [
              pkgs.ruby
              pkgs.bundix
              pkgs.go_latest
              pkgs.gopls
            ];

            shellHook = /* bash */ ''
              export BUNDLE_GEMFILE="$PWD/Gemfile"
              export BUNDLE_FROZEN=false
              export RUBYLIB="$PWD/lib''${RUBYLIB:+:$RUBYLIB}"
              export PATH="$PWD/exe''${PATH:+:$PATH}"
            '';
          };

          mruby = pkgs.mkShell {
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
              export BUNDLE_GEMFILE="$PWD/mruby/Gemfile"
              export BUNDLE_FROZEN=false
              export GEM_HOME="$(ruby -e 'print Gem.default_dir')"
              export GEM_PATH="$GEM_HOME"
            '';
          };
        };
      };
  };
}
