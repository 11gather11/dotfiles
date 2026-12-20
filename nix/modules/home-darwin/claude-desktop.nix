{
  pkgs,
  lib,
  config,
  helpers,
  ...
}:
let
  mergeConfig = helpers.mergeConfig pkgs;
  jsonFormat = pkgs.formats.json { };
  configPath = "${config.home.homeDirectory}/Library/Application Support/Claude/claude_desktop_config.json";

  settings = {
    # Disable the local workspace VM (vm_bundles/claudevm.bundle, ~11 GiB) that
    # Claude Desktop otherwise downloads and pre-warms in the background even
    # though Cowork tasks now run in the cloud.
    preferences.secureVmFeaturesEnabled = false;
  };
in
{
  home.activation.writeClaudeDesktopConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    $DRY_RUN_CMD ${mergeConfig} ${lib.escapeShellArg configPath} ${jsonFormat.generate "claude-desktop-config.json" settings}
  '';
}
