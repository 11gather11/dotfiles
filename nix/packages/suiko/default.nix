# Diagnostics for Japanese prose: whether it reads naturally, and where it does
# not. Deterministic — the same text always produces the same findings — which
# is what makes it usable from a hook rather than as a second opinion.
#
# Packaged from upstream's prebuilt release archives (which already embed the
# pinned SudachiDict) rather than compiled from source so updates are not
# coupled to Rust MSRV or build.rs dictionary URL changes. Pins live in
# nix/pins.json and are refreshed by .github/workflows/update-pins.yaml.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
}:

let
  pin = (builtins.fromJSON (builtins.readFile ../../pins.json)).suiko;
  system = stdenv.hostPlatform.system;
  target = pin.targets.${system} or (throw "suiko: unsupported system ${system}");
in
stdenv.mkDerivation {
  pname = "suiko";
  inherit (pin) version;

  src = fetchurl {
    url = "https://github.com/nwiizo/suiko/releases/download/v${pin.version}/suiko-v${pin.version}-${target.triple}.tar.gz";
    inherit (target) sha256;
  };

  nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];
  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [ stdenv.cc.cc.lib ];

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 suiko "$out/bin/suiko"
    runHook postInstall
  '';

  meta = {
    description = "Deterministic diagnostics for natural and readable Japanese writing";
    homepage = "https://github.com/nwiizo/suiko";
    mainProgram = "suiko";
    platforms = builtins.attrNames pin.targets;
  };
}
