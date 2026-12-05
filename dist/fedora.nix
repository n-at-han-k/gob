# Fedora RPM package for gob.
#
# Builds from the assembled Go source (gobSrc) with vendored Go modules from
# buildGoModule's goModules output.
{ pkgs, gob, gobSrc, version }:

let
  arch = {
    x86_64-linux = "x86_64";
    aarch64-linux = "aarch64";
  }.${pkgs.stdenv.hostPlatform.system} or (throw
    "unsupported system for rpm: ${pkgs.stdenv.hostPlatform.system}");
in
pkgs.stdenv.mkDerivation {
  pname = "gob-rpm";
  inherit version;

  dontUnpack = true;
  nativeBuildInputs = [ pkgs.rpm pkgs.go_1_27 pkgs.git ];

  buildPhase = ''
    runHook preBuild

    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"

    topdir="$TMPDIR/rpmbuild"
    mkdir -p "$topdir"/{BUILD,BUILDROOT,RPMS,SOURCES,SPECS,SRPMS,rpmdb,tmp}
    rpmdb --initdb --dbpath "$topdir/rpmdb"

    srcname="gob-${version}"
    srcdir="$TMPDIR/$srcname"
    cp -r ${gobSrc} "$srcdir"
    chmod -R u+w "$srcdir"
    cp -r ${gob.goModules} "$srcdir/vendor"
    chmod -R u+w "$srcdir/vendor"

    tar -C "$TMPDIR" -czf "$topdir/SOURCES/$srcname.tar.gz" "$srcname"

    cat > "$topdir/SPECS/gob.spec" <<'SPEC'
    Name:           gob
    Version:        ${version}
    Release:        1%{?dist}
    Summary:        A Ruby-to-Go transpiler

    License:        Apache-2.0
    URL:            https://github.com/n-at-han-k/gob
    Source0:        %{name}-%{version}.tar.gz

    BuildRequires:  golang
    BuildRequires:  git

    %description
    Gob transpiles a Ruby-shaped source language into Go.

    %prep
    %autosetup

    %build
    export GOPATH="$PWD/.gopath"
    export GOCACHE="$PWD/.gocache"
    export GO111MODULE=on
    export GOFLAGS="-mod=vendor"
    export GOPROXY=off
    export GOSUMDB=off
    export CGO_ENABLED=0
    go build -ldflags "-X main.Version=%{version}" -o gob ./cmd

    %install
    install -Dm755 gob %{buildroot}%{_bindir}/gob

    %check

    %files
    %license LICENSE
    %doc README.md
    %{_bindir}/gob

    %changelog
    * Tue Dec 01 2026 Nathan Kidd <nathankidd@hey.com> - ${version}-1
    - Release ${version}
    SPEC

    rpmbuild -ba \
      --nodeps \
      --define "_topdir $topdir" \
      --define "_dbpath $topdir/rpmdb" \
      --define "_tmppath $topdir/tmp" \
      --define "_prefix /usr" \
      --define "_exec_prefix /usr" \
      --define "_bindir /usr/bin" \
      --define "_libdir /usr/lib64" \
      --define "_datadir /usr/share" \
      --target ${arch} \
      "$topdir/SPECS/gob.spec"

    mkdir -p "$out"
    cp "$topdir"/RPMS/${arch}/*.rpm "$out/"
    cp "$topdir"/SRPMS/*.src.rpm "$out/"

    runHook postBuild
  '';

  dontInstall = true;
}
