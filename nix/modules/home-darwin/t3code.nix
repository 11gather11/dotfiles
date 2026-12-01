# T3 Code's own switches for its usage events and relay traces, beside the
# managed policy in darwin-system/t3code.nix. The policy already turns both off
# for the server and the desktop app; these keep them off for a server or `t3`
# CLI started outside the app, which reads only its environment.
# session-variables.nix also publishes them to launchd, where the app, started
# from the Dock, picks them up.
{
  home.sessionVariables = {
    T3CODE_TELEMETRY_ENABLED = "false";
    T3CODE_OTEL_SDK_DISABLED = "true";
  };
}
