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
  };

  # This flake is only used for its inputs.
  outputs = _: { };
}
