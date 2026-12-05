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

        prismGem = pkgs.fetchurl {
          url = "https://rubygems.org/downloads/prism-2.1.0.gem";
          sha256 = "1wq1fqa52h90hynqcbwf35iydnv4fl03y4pvj0rii4qfx9npq2hw";
        };

        prismSrc = pkgs.runCommand "prism-src" { nativeBuildInputs = [ pkgs.gnutar pkgs.gzip ]; } ''
          mkdir -p $out
          tar xf ${prismGem} data.tar.gz
          tar xzf data.tar.gz -C $out
        '';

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
              export LANG=C.UTF-8
              export LC_ALL=C.UTF-8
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

        mrubyNative = buildTask { name = "mruby-native"; task = "native"; };
        mrubyDewasm = buildTask { name = "mruby-dewasm"; task = "dewasm"; };

        gobAssembled = pkgs.stdenv.mkDerivation {
          pname = "gob-assembled";
          version = "unstable";
          src = ../.;

          nativeBuildInputs = [ pkgs.ruby pkgs.rake ];

          buildPhase = ''
            runHook preBuild
            export HOME=$TMPDIR
            mkdir -p mruby/out
            cp -r ${mrubyDewasm} mruby/out/mruby-dewasm
            cp -r ${mrubyNative} mruby/out/mruby-native
            cp -r ${syntaxTreeSrc} mruby/out/syntax-tree-src
            cp -r ${prettierPrintSrc} mruby/out/prettier-print-src
            chmod -R u+w mruby/out
            rake build:gob:assemble
            runHook postBuild
          '';

          installPhase = ''
            runHook preInstall
            cp -r build/. $out/
            runHook postInstall
          '';
        };

        gob = pkgs.buildGoModule {
          pname = "gob";
          version = "unstable";
          src = gobAssembled;

          vendorHash = "sha256-VWBQ1Zltk2JqcSUEmA1VrwbFRp4GT/U/tUVpRWSIwow=";

          env.CGO_ENABLED = "0";

          subPackages = [ "." ];

          meta.mainProgram = "gob";
        };
      in
      {
        packages = {
          inherit dewasm gob;
          prism-src = prismSrc;
          mruby-src = mrubySrc;
          go-mruby-pure = goMrubyPure;
          syntax-tree-src = syntaxTreeSrc;
          prettier-print-src = prettierPrintSrc;

          mruby-prism = buildTask { name = "mruby-prism"; };
          mruby-native = mrubyNative;
          mruby-wasm = buildTask { name = "mruby-wasm"; task = "wasm"; };
          mruby-dewasm = mrubyDewasm;

          default = mrubyDewasm;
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
              export GEM_HOME="$(ruby -e 'print Gem.default_dir')"
              export GEM_PATH="$GEM_HOME"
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
