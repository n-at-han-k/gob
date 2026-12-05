{
  description = "gob | a ruby -> go transpiler";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";

    # Bootstrap compiler: the last released `gob` binary, used to transpile
    # this tree's own cmd/ sources before buildGoModule compiles them.
    # Bump the version in both URLs and run `nix flake lock` on release.
    gob-bin-x86_64-linux = {
      url = "https://github.com/n-at-han-k/gob/releases/download/v2.0.0/gob_linux_amd64";
      flake = false;
    };
    gob-bin-aarch64-linux = {
      url = "https://github.com/n-at-han-k/gob/releases/download/v2.0.0/gob_linux_arm64";
      flake = false;
    };
  };

  outputs = inputs@{ flake-parts, ... }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
    in
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = supportedSystems;

      imports = [
        inputs.flake-parts.flakeModules.partitions
        ./mruby/flake-module.nix
      ];

      perSystem = { pkgs, self', system, ... }:
        let

          ffiPack = {
            x86_64-linux = { platform = "x86_64-linux-gnu"; sha256 = "0bbmph141hwnn3m4k8hx8nhy1imfjpz87h595ww4n1xf5r6b2gcx"; };
            aarch64-linux = { platform = "aarch64-linux-gnu"; sha256 = "1pw0q28nvllqysx7g9gv6vy2gz6csbiwm8rx37hzbn7zj5pz025j"; };
            aarch64-darwin = { platform = "arm64-darwin"; sha256 = "06q06ylk32yma6ms84sd6cxhlcvp1sbbyal58q51n98r2jpil1qr"; };
            x86_64-darwin = { platform = "x86_64-darwin"; sha256 = "15m4rlngxc2ff6pb4b1a11fbvkxl16vn4jgndh4kacng4c2kjw5a"; };
          }.${system};

          gobBootstrapBySystem = {
            x86_64-linux = inputs.gob-bin-x86_64-linux;
            aarch64-linux = inputs.gob-bin-aarch64-linux;
          };

          gobBootstrap = gobBootstrapBySystem.${system}
            or (throw "gob: no released bootstrap binary for system ${system} yet");

          # A `gob` on $PATH for devShell users, so a plain `rake build` has a
          # bootstrap compiler without needing the gob-lang gem. Omitted on
          # systems with no released binary yet (darwin).
          gobBootstrapShellPkgs = pkgs.lib.optional (gobBootstrapBySystem ? ${system}) (
            pkgs.runCommand "gob-bootstrap" { } ''
              install -Dm755 ${gobBootstrapBySystem.${system}} $out/bin/gob
            ''
          );

          gemset = import ./gemset.nix;

          gems = pkgs.bundlerEnv {
            name = "gob-gems";
            ruby = pkgs.ruby_4_0;
            gemfile = ./Gemfile;
            lockfile = ./Gemfile.lock;
            groups = [ "default" "development" ];
            gemset = pkgs.lib.recursiveUpdate gemset {
              ffi.platform = ffiPack.platform;
              ffi.source.sha256 = ffiPack.sha256;
            };
          };
          version = pkgs.lib.strings.trim (builtins.readFile ./VERSION);

          gobAssembled = pkgs.stdenv.mkDerivation {
            pname = "gob-assembled";
            inherit version;
            src = ./.;

            nativeBuildInputs = [ gems gems.wrappedRuby ];

            buildPhase = ''
              export HOME=$TMPDIR
              mkdir -p mruby/out $TMPDIR/bin
              install -Dm755 ${gobBootstrap} $TMPDIR/bin/gob
              export PATH="$TMPDIR/bin:$PATH"
              cp -r ${self'.packages.mruby-dewasm} mruby/out/mruby-dewasm
              cp -r ${self'.packages.mruby-wasm} mruby/out/mruby-wasm
              cp -r ${self'.packages.syntax-tree-src} mruby/out/syntax-tree-src
              cp -r ${self'.packages.prettier-print-src} mruby/out/prettier-print-src
              rake build:gob:assemble
              gob transpile cmd -o ./build/cmd
              cp cmd/gobby.txt build/cmd
              cp build/bundle.mrb build/cmd
              cp go.mod go.sum build/
              cp LICENSE README.md build/
            '';

            installPhase = ''
              cp -r build/ $out/
            '';
          };

          gob = pkgs.buildGoModule {
            pname = "gob";
            inherit version;
            src = gobAssembled;

            vendorHash = "sha256-VWBQ1Zltk2JqcSUEmA1VrwbFRp4GT/U/tUVpRWSIwow=";

            nativeBuildInputs = [ pkgs.pkg-config ];

            env.CGO_ENABLED = "0";

            ldflags = [ "-X main.Version=${version}" ];

            subPackages = [ "./cmd" ];

            postInstall = ''
              mv $out/bin/cmd $out/bin/gob
            '';

            meta = with pkgs.lib; {
              description = "ruby -> go transpiler";
              homepage = "https://github.com/n-at-han-k/gob";
              mainProgram = "gob";
              platforms = supportedSystems;
            };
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
              pkgs.bison
              pkgs.zig_0_16
              pkgs.go_latest
              pkgs.gopls
              pkgs.gnupg
              self'.packages.dewasm
            ] ++ gobBootstrapShellPkgs;

            shellHook = /* bash */ ''
              export GEM_PATH="${gems}/${pkgs.ruby_4_0.gemPath}"''${GEM_PATH:+:$GEM_PATH}
              export BUNDLE_FORCE_RUBY_PLATFORM=false
              export BUNDLE_GEMFILE="$PWD/Gemfile"
              export BUNDLE_FROZEN=false
              export PATH="$PWD/build:$PWD/hack:$PATH"
            '';
          };
        };
    };
}
