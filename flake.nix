{
  description = "gob | a ruby -> go transpiler";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs = inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      imports = [
        inputs.flake-parts.flakeModules.partitions
        ./mruby/flake-module.nix
      ];

      perSystem = { pkgs, self', ... }:
        let
          version = pkgs.lib.strings.trim (builtins.readFile ./VERSION);

          gemset = import ./gemset.nix;
          gems = pkgs.bundlerEnv {
            name = "gob-gems";
            ruby = pkgs.ruby;
            gemfile = ./Gemfile;
            lockfile = ./Gemfile.lock;
            inherit gemset;
          };

          gobAssembled = pkgs.stdenv.mkDerivation {
            pname = "gob-assembled";
            inherit version;
            src = ./.;

            nativeBuildInputs = [ pkgs.ruby pkgs.rake ];

            buildPhase = ''
              runHook preBuild
              export HOME=$TMPDIR
              mkdir -p mruby/out
              cp -r ${self'.packages.mruby-dewasm} mruby/out/mruby-dewasm
              cp -r ${self'.packages.mruby-wasm} mruby/out/mruby-wasm
              cp -r ${self'.packages.syntax-tree-src} mruby/out/syntax-tree-src
              cp -r ${self'.packages.prettier-print-src} mruby/out/prettier-print-src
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
            inherit version;
            src = gobAssembled;

            vendorHash = "sha256-VWBQ1Zltk2JqcSUEmA1VrwbFRp4GT/U/tUVpRWSIwow=";

            env.CGO_ENABLED = "0";

            subPackages = [ "." ];

            meta.mainProgram = "gob";
          };
        in
        {
          packages = {
            inherit gob;
            deb = import ./dist/debian.nix { inherit pkgs gob version; gobSrc = gobAssembled; };
            rpm = import ./dist/fedora.nix { inherit pkgs gob version; gobSrc = gobAssembled; };
          };

          devShells.default = pkgs.mkShell {
            nativeBuildInputs = [ pkgs.pkg-config ];

            buildInputs = [
              gems
              gems.wrappedRuby
              pkgs.bundix
              pkgs.rake
              pkgs.bison
              pkgs.zig_0_16
              pkgs.go_latest
              pkgs.gopls
              self'.packages.dewasm
            ];

            shellHook = /* bash */ ''
              export BUNDLE_FORCE_RUBY_PLATFORM=false
              export BUNDLE_GEMFILE="$PWD/Gemfile"
              export BUNDLE_FROZEN=false
              export RUBYLIB="$PWD/lib''${RUBYLIB:+:$RUBYLIB}"
              export PATH="$PWD/build:$PWD/exe''${PATH:+:$PATH}"
            '';
          };
        };
    };
}
