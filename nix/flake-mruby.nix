# The mruby branch's build: one static Go binary carrying a pure-Go mruby
# interpreter and gob's transpiler as embedded Ruby source.
#
# Imported by flake.nix so the existing outputs are left alone.
{ pkgs, system, mruby-src, go-mruby-pure, dewasm, prism, syntax_tree, prettier_print, src }:

let
  # Prism's Ruby API is half generated from templates/, and a checkout carries
  # only the templates. Generating it needs a host ruby and nothing else.
  prismLib = pkgs.runCommand "prism-ruby-lib" { nativeBuildInputs = [ pkgs.ruby ]; } ''
    cp -r ${prism} src
    chmod -R u+w src
    (cd src && ruby templates/template.rb)
    mkdir -p $out
    cp -r src/. $out/
  '';

  # The gem, with Prism's Ruby library copied into its mrblib so mrbc
  # compiles it into libmruby.a. It used to ride along as source in the
  # transpiler bundle -- 1.58 MB of it, 71% of the whole -- which meant
  # shipping Prism's Ruby twice over: once as the C parser already linked
  # into mruby, and again as text to be parsed at startup.
  mrbgem = pkgs.runCommand "mruby-prism" { nativeBuildInputs = [ pkgs.ruby ]; } ''
    cp -r ${src}/nix/mruby-prism $out
    chmod -R u+w $out
    ruby ${src}/nix/prism-mrblib.rb ${prismLib}/lib $out
  '';

  # Scan the Ruby that actually runs inside the embedded mruby (the
  # transpiler bundle + Prism's Ruby library) and emit a stripped mruby
  # gem config. The build uses this generated config instead of a hand-kept
  # gembox list, so the mruby interpreter is compiled with only the gems
  # the embedded code needs.
  gems = pkgs.runCommand "mruby-gems.rb" { nativeBuildInputs = [ pkgs.ruby ]; } ''
    ruby ${src}/nix/scan_mruby_symbols.rb \
      --prism-lib ${prismLib} \
      --emit-gems $out
  '';

  pipeline = import ./wasm.nix {
    inherit pkgs mruby-src go-mruby-pure dewasm gems mrbgem;
  };

  deps = pkgs.runCommand "gob-ruby-deps" { } ''
    mkdir -p $out
    cp -r ${prismLib} $out/prism
    cp -r ${syntax_tree} $out/syntax_tree
    cp -r ${prettier_print} $out/prettier_print
  '';

  # The Ruby the binary embeds: Prism's API, its Ripper emulation,
  # syntax_tree, and gob's transpiler out of this tree.
  bundle = pkgs.runCommand "gob-bundle" { nativeBuildInputs = [ pkgs.ruby ]; } ''
    mkdir -p $out
    ruby ${src}/nix/assemble.rb ${deps} $out/bundle.rb
  '';

in
{
  inherit bundle deps gems;
  inherit (pipeline) wasm mrubyvm dewasm;

  # The bundle compiled to mruby bytecode, which is what the binary embeds.
  bytecode = pipeline.bytecode bundle;
}
