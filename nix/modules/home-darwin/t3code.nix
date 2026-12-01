{
  pkgs,
  lib,
  config,
  helpers,
  ...
}:
let
  mergeConfig = helpers.mergeConfig pkgs;

  # The iPad and iPhone come in through Tailscale Serve, which gives the Mac an
  # HTTPS address on the tailnet and proxies it to loopback, so the server never
  # listens on the LAN. darwin-system/t3code.nix blocks the port there too.
  desktopSettings = {
    serverExposureMode = "local-only";
    tailscaleServeEnabled = true;
  };
in
{
  # T3 Code's own switches for its usage events and relay traces, beside the
  # managed policy in darwin-system/t3code.nix. The policy already turns both
  # off for the server and the desktop app; these keep them off for a server
  # or `t3` CLI started outside the app, which reads only its environment.
  # session-variables.nix also publishes them to launchd, where the app,
  # started from the Dock, picks them up.
  home.sessionVariables = {
    T3CODE_TELEMETRY_ENABLED = "false";
    T3CODE_OTEL_SDK_DISABLED = "true";
  };

  # Merged rather than linked: the app rewrites this file itself (window
  # bounds, and these same switches from its settings UI), which would replace
  # a store symlink and break the next switch. Read when the app starts.
  home.activation.writeT3codeDesktopSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    $DRY_RUN_CMD ${mergeConfig} ${lib.escapeShellArg "${config.home.homeDirectory}/.t3/userdata/desktop-settings.json"} ${
      (pkgs.formats.json { }).generate "t3code-desktop-settings.json" desktopSettings
    }
  '';
}
