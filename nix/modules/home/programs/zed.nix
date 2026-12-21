{
  helpers,
  lib,
  pkgs,
  ...
}:
{
  programs.zed-editor = {
    enable = true;
    package = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin null;
    mutableUserSettings = true;
    extensions = [
      "catppuccin"
      "nix"
    ];
    userSettings = {
      theme = helpers.theme.editor.theme;
      vim_mode = false;
      disable_ai = true;
      telemetry = {
        diagnostics = false;
        metrics = false;
      };
      buffer_font_family = helpers.theme.editor.font;
      buffer_font_size = helpers.theme.editor.size;
      tab_size = 2;
      autosave.after_delay.milliseconds = 1000;
      soft_wrap = "none";
      minimap.show = "never";
      inlay_hints.enabled = false;
      indent_guides = {
        enabled = true;
        coloring = "indent_aware";
      };
      colorize_brackets = true;
      project_panel.dock = "right";
      languages.Nix = {
        language_servers = [
          "nixd"
          "!nil"
        ];
        formatter.external = {
          command = lib.getExe pkgs.nixfmt;
          arguments = [ "-" ];
        };
        format_on_save = "on";
      };
    };
  };
}
