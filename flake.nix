{
  description = "gob | a ruby -> go transpiler";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";

    mruby.url = "path:./mruby";

    prism = {
      url = "github:ruby/prism/v1.9.0";
      flake = false;
    };
    syntax_tree = {
      url = "github:ruby-syntax-tree/syntax_tree/v6.3.0";
      flake = false;
    };
    prettier_print = {
      url = "github:ruby-syntax-tree/prettier_print/v1.2.1";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, flake-utils, mruby, prism, syntax_tree, prettier_print }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };
        go = pkgs.go_latest;
      in
      {
        packages = {
          prism-src = pkgs.runCommand "prism-src" { nativeBuildInputs = [ pkgs.ruby ]; } ''
            cp -r ${prism} src
            chmod -R u+w src
            (cd src && ruby templates/template.rb)
            mkdir -p $out
            cp -r src/. $out/
          '';

          gob-binary = pkgs.buildGoModule {
            pname = "gob";
            version = "dev";
            src = ./.;
            vendorHash = null;

            nativeBuildInputs = [ pkgs.ruby ];

            preBuild = ''
              # Generate Prism's Ruby library (templates -> lib/prism).
              cp -r ${prism} /tmp/prism-src
              chmod -R u+w /tmp/prism-src
              (cd /tmp/prism-src && ruby templates/template.rb)

              # Assemble the Ruby source bundle (Prism + syntax_tree + gob).
              mkdir -p /tmp/gob-bundle-deps
              cp -r /tmp/prism-src /tmp/gob-bundle-deps/prism
              cp -r ${syntax_tree} /tmp/gob-bundle-deps/syntax_tree
              cp -r ${prettier_print} /tmp/gob-bundle-deps/prettier_print
              ruby ${./mruby/gob/assemble.rb} /tmp/gob-bundle-deps /tmp/bundle.rb

              # Compile the embedded Ruby source to bytecode for this VM.
              ${mruby.packages.${system}.mruby-wasm}/bin/mrbc -o mruby/gob/bundle.mrb /tmp/bundle.rb

              # Refresh the generated mruby VM (dewasm output).
              cp ${mruby.packages.${system}.mruby-dewasm}/mruby_gen.go mruby/mruby-dewasm/mruby_gen.go
              cp ${mruby.packages.${system}.mruby-dewasm}/mruby_gen.dat mruby/mruby-dewasm/mruby_gen.dat
            '';

            ldflags = [ "-s" "-w" ];
            env.CGO_ENABLED = 0;
          };

          default = self.packages.${system}.gob-binary;
        };

        devShells.default = pkgs.mkShell {
          nativeBuildInputs = [ pkgs.pkg-config ];

          buildInputs = [
            pkgs.ruby
            pkgs.bundix
            pkgs.go-task
            go
            pkgs.gopls
            pkgs.git
            pkgs.libyaml
            pkgs.openssl
          ];

          shellHook = /* bash */ ''
            export BUNDLE_GEMFILE="$PWD/Gemfile"
            export BUNDLE_FROZEN=false
            export RUBYLIB="$PWD/lib''${RUBYLIB:+:$RUBYLIB}"
            export PATH="$PWD/exe''${PATH:+:$PATH}"
            if [ -w gemset.nix ]; then bundix -l; fi
          '';
        };
      });
}
