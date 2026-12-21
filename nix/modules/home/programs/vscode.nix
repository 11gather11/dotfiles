{
  helpers,
  lib,
  pkgs,
  ...
}:
{
  programs.vscode = {
    enable = true;
    package = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin null;
    # VS Code writes enable-crash-reporter into argv.json on first launch unless
    # it is already there, and the file is read-only once Nix owns it.
    argvSettings = {
      locale = "ja";
      enable-crash-reporter = false;
    };
    profiles.default = {
      mutableUserSettings = true;
      extensions = with pkgs.vscode-extensions; [
        ms-ceintl.vscode-language-pack-ja
        catppuccin.catppuccin-vsc
        jnoortheen.nix-ide
        bradlc.vscode-tailwindcss
        ms-vsliveshare.vsliveshare
      ];
      userSettings = {
        "workbench.colorTheme" = helpers.theme.editor.theme;
        "editor.fontFamily" = helpers.theme.editor.font;
        "editor.fontSize" = helpers.theme.editor.size;
        "editor.tabSize" = 2;
        "files.autoSave" = "afterDelay";
        "files.autoSaveDelay" = 1000;
        "editor.wordWrap" = "off";
        "editor.minimap.enabled" = false;
        "editor.inlayHints.enabled" = "off";
        "editor.guides.bracketPairs" = true;
        "workbench.sideBar.location" = "right";
        "telemetry.telemetryLevel" = "off";
        "chat.disableAIFeatures" = true;
        "settingsSync.ignoredSettings" = [
          "simpleLspClient.servers"
          "simpleLspClient.formatters"
          "nix.serverPath"
          "nix.serverSettings"
        ];
        "[nix]" = {
          "editor.defaultFormatter" = "jnoortheen.nix-ide";
          "editor.formatOnSave" = true;
        };
        "nix.enableLanguageServer" = true;
        "nix.serverPath" = lib.getExe pkgs.nixd;
        "nix.serverSettings".nixd.formatting.command = [ (lib.getExe pkgs.nixfmt) ];
      };
    };
  };
}
