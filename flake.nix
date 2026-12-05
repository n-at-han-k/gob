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

      perSystem = { pkgs, self', system, ... }:
        let
          version = pkgs.lib.strings.trim (builtins.readFile ./VERSION);

          ffiPack = {
            x86_64-linux = { platform = "x86_64-linux-gnu"; sha256 = "0bbmph141hwnn3m4k8hx8nhy1imfjpz87h595ww4n1xf5r6b2gcx"; };
            aarch64-linux = { platform = "aarch64-linux-gnu"; sha256 = "1pw0q28nvllqysx7g9gv6vy2gz6csbiwm8rx37hzbn7zj5pz025j"; };
            aarch64-darwin = { platform = "arm64-darwin"; sha256 = "06q06ylk32yma6ms84sd6cxhlcvp1sbbyal58q51n98r2jpil1qr"; };
            x86_64-darwin = { platform = "x86_64-darwin"; sha256 = "15m4rlngxc2ff6pb4b1a11fbvkxl16vn4jgndh4kacng4c2kjw5a"; };
          }.${system};

          gobPack = (import ./gob-lang.nix).${system};

          gemset = import ./gemset.nix;

          gems = pkgs.bundlerEnv {
            name = "gob-gems";
            ruby = pkgs.ruby_4_0;
            gemfile = ./Gemfile;
            lockfile = ./Gemfile.lock;
            groups = [ "default" "development" ];
            gemset = gemset
              // pkgs.lib.optionalAttrs (gemset ? ffi) {
                ffi = gemset.ffi // {
                  inherit (ffiPack) platform;
                  source = gemset.ffi.source // { inherit (ffiPack) sha256; };
                };
              }
              // pkgs.lib.optionalAttrs (gemset ? gob-lang) {
                gob-lang = gemset.gob-lang // {
                  inherit (gobPack) platform;
                  source = gemset.gob-lang.source // { inherit (gobPack) sha256; };
                };
              };
          };

          gobAssembled = pkgs.stdenv.mkDerivation {
            pname = "gob-assembled";
            inherit version;
            src = ./.;

            nativeBuildInputs = [ pkgs.rake gems gems.wrappedRuby ];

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
