{
  pkgs,
  lib,
  config,
  helpers,
  ...
}:
let
  ghosttySettings = {
    font-family = "PlemolJP Console NF";
    font-size = 13;
    font-feature = [ "-dlig" ];

    background-opacity = 0.85;
    background-blur-radius = 20;

    theme = helpers.theme.ghostty;

    shell-integration = "fish";
    shell-integration-features = "no-cursor";

    cursor-style = "block";
    cursor-style-blink = false;

    mouse-hide-while-typing = true;

    working-directory = "inherit";

    # Option sends Alt rather than composing a character. Terminal programs
    # put real bindings there — snacks' explorer hides dotfiles behind alt+h,
    # which on the default setting types ˙ and reaches nothing — and the
    # characters it gives up (å, ø, ¬) are not ones typed here.
    macos-option-as-alt = true;
  };
in
{
  # Ghostty terminal configuration
  # On macOS, Ghostty is installed via Homebrew, so we use xdg.configFile directly
  # On Linux, we use the full programs.ghostty module with pkgs.ghostty
  programs.ghostty = lib.mkIf (!pkgs.stdenv.hostPlatform.isDarwin) {
    enable = true;
    package = pkgs.ghostty;
    enableFishIntegration = true;
    settings = ghosttySettings;
  };

  # On macOS, just generate the config file (Ghostty installed via Homebrew)
  xdg.configFile."ghostty/config" = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    text = lib.concatStringsSep "\n" (
      lib.mapAttrsToList (
        name: value:
        if builtins.isList value then
          lib.concatMapStringsSep "\n" (v: "${name} = ${toString v}") value
        else if builtins.isBool value then
          "${name} = ${if value then "true" else "false"}"
        else
          "${name} = ${toString value}"
      ) ghosttySettings
    );
  };

  # Ghostty on macOS also looks for config in Application Support
  # Create a symlink to ensure it finds our XDG config
  home.activation.linkGhosttyConfig = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (
    lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      ${helpers.activation.mkLinkForce}
      link_force "${config.xdg.configHome}/ghostty/config" "${config.home.homeDirectory}/Library/Application Support/com.mitchellh.ghostty/config"
    ''
  );
}
