# Debian/Ubuntu package build for gob.
#
# Builds from the assembled Go source (gobSrc) using dpkg-buildpackage.
# Go module dependencies are vendored from buildGoModule's goModules output.
{ pkgs, gob, gobSrc, version }:

let
  arch = {
    x86_64-linux = "amd64";
    aarch64-linux = "arm64";
  }.${pkgs.stdenv.hostPlatform.system} or (throw
    "unsupported system for deb: ${pkgs.stdenv.hostPlatform.system}");
in
pkgs.stdenv.mkDerivation {
  pname = "gob-deb";
  inherit version;

  dontUnpack = true;
  nativeBuildInputs = [ pkgs.dpkg pkgs.gnumake pkgs.go_1_27 pkgs.git ];

  buildPhase = ''
    runHook preBuild

    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"

    pkgname="gob"
    srcdir="$TMPDIR/$pkgname-${version}"
    cp -r ${gobSrc} "$srcdir"
    chmod -R u+w "$srcdir"
    cp -r ${gob.goModules} "$srcdir/vendor"
    chmod -R u+w "$srcdir/vendor"

    mkdir -p "$srcdir/debian/source"

    cat > "$srcdir/debian/source/format" <<'EOF'
    3.0 (native)
    EOF

    cat > "$srcdir/debian/control" <<'EOF'
    Source: gob
    Section: devel
    Priority: optional
    Maintainer: Nathan Kidd <nathankidd@hey.com>
    Build-Depends: golang-any, git
    Standards-Version: 4.7.0
    Homepage: https://github.com/n-at-han-k/gob
    Rules-Requires-Root: no

    Package: gob
    Architecture: amd64 arm64
    Description: A Ruby-to-Go transpiler
     Gob transpiles a Ruby-shaped source language into Go.
    EOF

    cat > "$srcdir/debian/rules" <<'RULES'
    #!/usr/bin/make -f

    export GOPATH=$(CURDIR)/.gopath
    export GOCACHE=$(CURDIR)/.gocache
    export GO111MODULE=on
    export GOFLAGS=-mod=vendor
    export GOPROXY=off
    export GOSUMDB=off
    export CGO_ENABLED=0

    %:
    	@true

    clean:
    	rm -rf gob .gopath .gocache debian/gob debian/files debian/substvars

    build:
    	go build -ldflags "-X main.Version=${version}" -o gob ./cmd

    binary: binary-arch

    binary-arch: build
    	rm -rf debian/gob
    	install -Dm755 gob debian/gob/usr/bin/gob
    	install -d debian/gob/DEBIAN
    	: > debian/substvars
    	dpkg-gencontrol -pgob -Pdebian/gob
    	dpkg-deb --root-owner-group --build debian/gob ..
    RULES
    chmod +x "$srcdir/debian/rules"
    sed -i "1s|^#!.*|#!$(command -v make) -f|" "$srcdir/debian/rules"

    cat > "$srcdir/debian/changelog" <<EOF
    gob (${version}) unstable; urgency=medium

      * Release ${version}.

     -- Nathan Kidd <nathankidd@hey.com>  Tue, 01 Dec 2026 00:00:00 +0000
    EOF

    cat > "$srcdir/debian/copyright" <<'EOF'
    Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/
    Upstream-Name: gob
    Source: https://github.com/n-at-han-k/gob

    Files: *
    Copyright: 2026 Nathan Kidd
    License: Apache-2.0
    EOF

    mkdir -p "$TMPDIR/dpkg/updates" "$TMPDIR/bin"
    touch "$TMPDIR/dpkg/status" "$TMPDIR/dpkg/available"

    real_genchanges=$(command -v dpkg-genchanges)
    cat > "$TMPDIR/bin/dpkg-genchanges" <<WRAP
    #!/bin/sh
    args=""
    for a in "\$@"; do
      case "\$a" in
        --admindir=*) ;;
        *) args="\$args \"\$a\"" ;;
      esac
    done
    eval exec "$real_genchanges" \$args
    WRAP
    chmod +x "$TMPDIR/bin/dpkg-genchanges"
    export PATH="$TMPDIR/bin:$PATH"

    cd "$srcdir"
    dpkg-buildpackage -us -uc -b -d \
      --buildinfo-option=--admindir="$TMPDIR/dpkg"

    mkdir -p "$out"
    cp "$TMPDIR"/*.deb "$out/"
    cp "$TMPDIR"/*.changes "$out/" || true
    cp "$TMPDIR"/*.buildinfo "$out/" || true

    runHook postBuild
  '';

  dontInstall = true;
}
