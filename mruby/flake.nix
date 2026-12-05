{
  description = "Private inputs for the mruby partition. Used by the top-level flake via flake-parts partitions.";

  inputs = {
    dewasm-src = {
      url = "github:dewasm/dewasm/c89662a8904df918477d680903141d5086f0e39c";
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

    prism = {
      url = "github:ruby/prism/v1.9.0";
      flake = false;
    };

    mruby-src = {
      url = "git+https://github.com/mruby/mruby?rev=6973b22885b1d76868832d4a1c83fca5304af3b6&submodules=1";
      flake = false;
    };

    go-mruby-pure = {
      url = "github:dewasm/go-mruby-pure";
      flake = false;
    };
  };

  # This flake is only used for its inputs.
  outputs = _: { };
}
