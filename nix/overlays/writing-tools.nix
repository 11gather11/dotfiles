_final: prev: {
  # Japanese prose diagnostics, packaged from upstream release binaries because
  # nixpkgs does not carry it; see nix/packages/suiko and nix/pins.json.
  suiko = prev.callPackage ../packages/suiko { };
}
