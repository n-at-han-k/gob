{
  description = "gob | a ruby -> go transpiler";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    utils.url = "github:numtide/flake-utils";

    # The mruby branch's build: see nix/flake-mruby.nix. These are only used
    # by the mruby-* and bundle outputs; the spinel build below ignores them.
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
    # Pinned: the serialized AST format is version locked to what the
    # mruby-prism gem's Prism.dump writes.
    prism = {
      url = "github:ruby/prism/v2.1.0";
      flake = false;
    };
    syntax_tree = {
      url = "github:ruby-syntax-tree/syntax_tree";
      flake = false;
    };
    prettier_print = {
      url = "github:ruby-syntax-tree/prettier_print";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, utils, ... }@inputs:
    utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};

        ruby = pkgs.ruby_4_0;
        go = pkgs.go_1_27;

        # bundix wraps itself with a bundler built for nixpkgs' *default* ruby,
        # so `bundix -l` would resolve the lockfile against 3.4 and reject every
        # gem that wants >= 4.0.
        bundix = pkgs.bundix.override {
          bundler = pkgs.bundler.override { inherit ruby; };
        };

        gemset = import ./gemset.nix;

        ffiPack = {
          x86_64-linux = { platform = "x86_64-linux-gnu"; sha256 = "0bbmph141hwnn3m4k8hx8nhy1imfjpz87h595ww4n1xf5r6b2gcx"; };
          aarch64-linux = { platform = "aarch64-linux-gnu"; sha256 = "1pw0q28nvllqysx7g9gv6vy2gz6csbiwm8rx37hzbn7zj5pz025j"; };
          aarch64-darwin = { platform = "arm64-darwin"; sha256 = "06q06ylk32yma6ms84sd6cxhlcvp1sbbyal58q51n98r2jpil1qr"; };
          x86_64-darwin = { platform = "x86_64-darwin"; sha256 = "15m4rlngxc2ff6pb4b1a11fbvkxl16vn4jgndh4kacng4c2kjw5a"; };
        }.${system};

        gems = pkgs.bundlerEnv {
          name = "gob-gems";
          inherit ruby;
          gemfile = ./Gemfile;
          lockfile = ./Gemfile.lock;
          groups = [ "default" "development" ];
          gemset = gemset
            // pkgs.lib.optionalAttrs (gemset ? ffi) {
              ffi = gemset.ffi // {
                inherit (ffiPack) platform;
                source = gemset.ffi.source // { inherit (ffiPack) sha256; };
              };
            };
        };


        gobVersion =
          builtins.head (builtins.match ''.*VERSION = "([^"]+)".*''
            (builtins.readFile ./lib/gob/version.rb));

        # Only the Ruby that gets compiled. `src = ./.` would drag in refs/
        # (ten submodule checkouts) and res/, and any of it changing would
        # rebuild this for no reason.
        gobSource = pkgs.lib.fileset.toSource {
          root = ./.;
          fileset = pkgs.lib.fileset.unions [ ./lib ./exe ];
        };

        # Spinel has no RubyGems. `require "name"` resolves against -I feature
        # roots at compile time and nothing is searched at runtime -- see its
        # docs/require.md -- so the dependency sources bundlerEnv has already
        # unpacked into the store are handed straight to the compiler. The gem
        # set stays the one Gemfile.lock pins, via gemset.nix, for the devshell
        # too; this only takes a writable copy of it to prune.
        #
        # Copy one gem's source out of the store so a build-time patch can be
        # applied to it. -L matters: the gem directories inside a bundlerEnv
        # are symlinks into per-gem store paths, so a plain cp -r copies links
        # back into the read-only store and every patch fails with EROFS.
        #
        # Each patch ends in an assertion, so a gem bump that moves the code
        # out from under a sed fails here instead of silently compiling the
        # unpatched source.
        patchedGem = { name, glob, script }:
          pkgs.runCommand "${name}-spinel-src" { } ''
            mkdir -p $out
            cp -rL ${gems}/lib/ruby/gems/*/gems/${glob}/. $out/
            chmod -R u+w $out
            ${script}
          '';

        # spinel compiles `autoload` targets eagerly -- with no runtime loading
        # there is no later moment to do it in -- so RakeCompat has to survive
        # the subset even though gob never uses it. It does not: it defines
        # methods in an instance_eval on a dynamic receiver. Drop the autoload.
        thorSrc = patchedGem {
          name = "thor";
          glob = "thor-[0-9]*";
          script = ''
            sed -i '/autoload :RakeCompat/d' $out/lib/thor/base.rb
            ! grep -q RakeCompat $out/lib/thor/base.rb
          '';
        };

        # spinel cannot hold Regexp::Parser beside the parser gem's top-level
        # Parser -- "spinel cannot keep the two apart; rename one of them" --
        # and the nested one is much the cheaper to move: 14 references in
        # regexp_parser, 3 in rubocop, nothing else in the set. The declaration
        # is `class Regexp::Parser`, so the same rewrite catches it.
        #
        # \b after Parser keeps Regexp::ParserError intact while still
        # rewriting Regexp::Parser::Error.
        regexpParserRename = ''
          find $out -name '*.rb' -exec \
            sed -i 's/\bRegexp::Parser\b/Regexp::ReParser/g' {} +
        '';

        regexpParserSrc = patchedGem {
          name = "regexp_parser";
          glob = "regexp_parser-[0-9]*";
          script = regexpParserRename + ''
            # version.rb is the one place that opens the class nested
            # (`class Regexp` / `class Parser`) rather than as a path.
            sed -i 's/^\( *\)class Parser$/\1class ReParser/' \
              $out/lib/regexp_parser/version.rb
            ! grep -rqn 'Regexp::Parser\b' $out --include='*.rb'
            grep -q 'class ReParser' $out/lib/regexp_parser/version.rb
          '';
        };

        rubocopSrc = patchedGem {
          name = "rubocop";
          glob = "rubocop-[0-9]*";
          script = regexpParserRename + ''
            ! grep -rqn 'Regexp::Parser\b' $out --include='*.rb'
          '';
        };

        # The gems whose sources are patched above; their store copies are
        # skipped so the patched root is the only one the compiler sees.
        patchedRoots = [ thorSrc regexpParserSrc rubocopSrc ];

        # The mruby branch: mruby compiled to wasm, translated to Go, and
        # gob's transpiler embedded in a static binary.
        mrubyBuild = import ./nix/flake-mruby.nix {
          inherit pkgs system;
          inherit (inputs) mruby-src go-mruby-pure dewasm prism syntax_tree prettier_print;
          src = ./.;
        };

      in
      {

        packages = {
          # mruby branch outputs.
          inherit (mrubyBuild) bundle bytecode wasm mrubyvm dewasm;
        };

        devShells.default = pkgs.mkShell {
          nativeBuildInputs = [ pkgs.pkg-config ];

          buildInputs = [
            gems
            gems.wrappedRuby

            bundix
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

            # Services run this shell too, sometimes as a user who cannot write
            # the checkout; skip the regen rather than dump a backtrace.
            if [ -w gemset.nix ]; then bundix -l; fi
          '';
        };
      });
}
