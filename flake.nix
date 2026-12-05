{
  description = "gob | a ruby -> go transpiler";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";

    mruby.url = "path:./mruby";

    syntax_tree = {
      url = "github:ruby-syntax-tree/syntax_tree/v6.3.0";
      flake = false;
    };
    prettier_print = {
      url = "github:ruby-syntax-tree/prettier_print/v1.2.1";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, flake-utils, mruby, syntax_tree, prettier_print }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };
        go = pkgs.go_latest;
      in
      {
        packages = {
          mruby-dewasm = mruby.packages.${system}.mruby-dewasm;

          syntax_tree-src = pkgs.runCommand "syntax_tree-src" { } "cp -r ${syntax_tree} $out";
          prettier_print-src = pkgs.runCommand "prettier_print-src" { } "cp -r ${prettier_print} $out";
        };

        devShells.default = pkgs.mkShell {
          nativeBuildInputs = [ pkgs.pkg-config ];

          buildInputs = [
            pkgs.ruby
            pkgs.bundix
            go
            pkgs.gopls
          ];

          shellHook = /* bash */ ''
            export BUNDLE_GEMFILE="$PWD/Gemfile"
            export BUNDLE_FROZEN=false
            export RUBYLIB="$PWD/lib''${RUBYLIB:+:$RUBYLIB}"
            export PATH="$PWD/exe''${PATH:+:$PATH}"
          '';
        };
      });
}
