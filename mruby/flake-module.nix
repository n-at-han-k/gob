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

        prismSrc = pkgs.stdenv.mkDerivation {
          pname = "prism-src";
          version = "unstable";
          src = inputs.prism;

          nativeBuildInputs = [ pkgs.ruby ];

          dontConfigure = true;
          buildPhase = "ruby templates/template.rb";
          installPhase = ''
            mkdir -p $out
            cp -r . $out
          '';
        };

        mrubySrc = pkgs.runCommand "mruby-src" { } "cp -r ${inputs.mruby-src} $out";
        goMrubyPure = pkgs.runCommand "go-mruby-pure" { } "cp -r ${inputs.go-mruby-pure} $out";
        syntaxTreeSrc = pkgs.runCommand "syntax_tree-src" { } "cp -r ${inputs.syntax_tree} $out";
        prettierPrintSrc = pkgs.runCommand "prettier_print-src" { } "cp -r ${inputs.prettier_print} $out";

        seed = ''
          mkdir -p mruby/out
          cp -r ${prismSrc} mruby/out/prism-src
          cp -r ${mrubySrc} mruby/out/mruby-src
          cp -r ${goMrubyPure} mruby/out/go-mruby-pure
          cp -r ${syntaxTreeSrc} mruby/out/syntax-tree-src
          cp -r ${prettierPrintSrc} mruby/out/prettier-print-src
          chmod -R u+w mruby/out
        '';

        buildTask = { name, task ? name }:
          pkgs.stdenv.mkDerivation {
            pname = name;
            version = "unstable";
            src = ../.;

            nativeBuildInputs = [ pkgs.ruby pkgs.rake pkgs.bison pkgs.zig_0_16 pkgs.go dewasm ];

            buildPhase = ''
              runHook preBuild
              export HOME=$TMPDIR
              ${seed}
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
          prism-src = prismSrc;
          mruby-src = mrubySrc;
          go-mruby-pure = goMrubyPure;
          syntax_tree-src = syntaxTreeSrc;
          prettier_print-src = prettierPrintSrc;
          syntax-tree-src = syntaxTreeSrc;
          prettier-print-src = prettierPrintSrc;

          mruby-prism = buildTask { name = "mruby-prism"; };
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
