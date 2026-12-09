{
  lib,
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    # Essentials
    curl
    # VCS
    git
    git-lfs
    ghq
    (writeShellScriptBin "ghq-work" ''
      export GHQ_ROOT="$HOME/ghq-work"
      exec ${lib.getExe ghq} "$@"
    '')
    lazygit
    # Security
    tirith
    # Search & file utilities
    ripgrep
    # Structural search, which rg cannot do. agents/shared/tools.md sends
    # agents to it, so it has to be on PATH rather than fetched on demand.
    ast-grep
    fd
    fzf
    zoxide

    # Japanese prose diagnostics. Installed globally rather than per project:
    # the Japanese written here is mostly agent-written, in this repository and
    # in every checkout beside it. See nix/packages/suiko.
    suiko
    bat
    eza
    jq
    dust
    delta
    vivid
    trash-cli
    # Development languages & package managers
    nodejs_24
    # Upstream's own build, not nixpkgs'. See nix/flake/shared.nix for why the
    # newer bun is added under its own name instead of replacing nixpkgs'.
    bun-upstream
    pnpm
    uv
    #LSP
    nixd
  ];
}
