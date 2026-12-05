{ lib
, stdenvNoCC
, fetchurl
, installShellFiles
, version ? "2.0.0"
, binaries ? import ./gob-binaries.nix
}:

let
  system = stdenvNoCC.hostPlatform.system;
  asset = {
    x86_64-linux = "gob_linux_amd64";
    aarch64-linux = "gob_linux_arm64";
  }.${system} or (throw "gob: unsupported system ${system}");
  sha256 = binaries.${version}.${system}
    or (throw "gob: no binary hash for version ${version} on ${system}");
in
stdenvNoCC.mkDerivation {
  pname = "gob";
  inherit version;

  src = fetchurl {
    url = "https://github.com/n-at-han-k/gob/releases/download/v${version}/${asset}";
    inherit sha256;
  };

  dontUnpack = true;

  nativeBuildInputs = [ installShellFiles ];

  installPhase = ''
    runHook preInstall

    install -Dm755 $src $out/bin/gob

    if [ -x $out/bin/gob ]; then
      installShellCompletion --cmd gob \
        --bash <($out/bin/gob completion bash) \
        --zsh <($out/bin/gob completion zsh) \
        --fish <($out/bin/gob completion fish) || true
    fi

    runHook postInstall
  '';

  meta = with lib; {
    description = "A Ruby-to-Go transpiler";
    homepage = "https://github.com/n-at-han-k/gob";
    license = licenses.asl20;
    mainProgram = "gob";
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    sourceProvenance = with sourceTypes; [ binaryNativeCode ];
  };
}
