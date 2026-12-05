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
    dewasm = {
      url = "github:dewasm/dewasm/c89662a8904df918477d680903141d5086f0e39c";
      flake = false;
    };
    prism = {
      url = "github:ruby/prism/v1.9.0";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, flake-utils, mruby-src, go-mruby-pure, dewasm, prism }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };
        src = ./..;
      in
      {
        packages = {
          mruby-native = import ./native.nix {
            inherit pkgs mruby-src prism src;
          };

          mruby-wasm = import ./wasm.nix {
            inherit pkgs mruby-src go-mruby-pure prism src;
          };

          mruby-dewasm = import ./dewasm.nix {
            inherit pkgs dewasm;
            mrubyWasm = self.packages.${system}.mruby-wasm;
          };

          default = self.packages.${system}.mruby-wasm;
        };
      });
}
