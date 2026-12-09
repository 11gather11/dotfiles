{ inputs, ... }:
{
  imports = [ inputs.direnv-instant.homeModules.direnv-instant ];

  programs.direnv = {
    enable = true;
    # direnv-instant owns the interactive zsh hook (guarded by SKIP_DIRENV in
    # programs/zsh.nix); disable the plain direnv hook so it cannot fire twice.
    enableZshIntegration = false;
    # direnv-instant applies its cached environment on revisit; nix-direnv's
    # gcroots are what keep the store paths in that cache from being collected.
    nix-direnv.enable = true;
    config = {
      global = {
        warn_timeout = "0s";
        hide_env_diff = true;
      };
    };
    stdlib = ''
      export DIRENV_LOG_FORMAT=""
    '';
  };

  # Runs direnv in a daemon so the prompt returns before a slow .envrc
  # finishes. The zsh hook is sourced from programs/zsh.nix behind a
  # SKIP_DIRENV guard so code-review shell snapshots stay out of shellHooks.
  programs.direnv-instant = {
    enable = true;
    enableBashIntegration = false;
    enableZshIntegration = false;
    enableFishIntegration = false;
    enableNushellIntegration = false;
  };
}
