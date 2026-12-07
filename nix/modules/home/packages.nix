{
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    # Essentials
    curl
    htop
    fish
    # VCS
    git
    git-lfs
    ghq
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
    devenv
    nodejs_24
    # Upstream's own build, not nixpkgs'. See nix/flake/shared.nix for why the
    # newer bun is added under its own name instead of replacing nixpkgs'.
    bun-upstream
    pnpm
    uv
    # Misc utilities
    fixjson
    #LSP
    nixd
  ];
}
