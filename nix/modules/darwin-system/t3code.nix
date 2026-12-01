{ pkgs, ... }:
let
  # The T3 Code server enforces this for the desktop app, browsers and the
  # mobile apps alike, and unlike an environment variable or a user setting it
  # cannot be turned back on from the app. It is read when the server starts.
  policy = (pkgs.formats.json { }).generate "t3code-policy.json" {
    schemaVersion = 1;
    # Required: without it T3 Code refuses to start. Settings it locks show
    # this name.
    organization = "11gather11";
    limits = {
      # Product events and relay traces sent to T3's services.
      telemetry = false;
      # T3 Connect relays the session through T3's tunnel; the iPad and iPhone
      # reach this Mac over Tailscale instead.
      connect = false;
      # Webhook deliveries go through that same relay.
      webhookTasks = false;
    };
  };
in
{
  # The policy must be writable only by administrators, so the app (and an
  # agent running under it) cannot loosen it.
  system.activationScripts.postActivation.text = ''
    mkdir -p "/Library/Application Support/T3Code"
    install -m 0644 -o root -g wheel ${policy} "/Library/Application Support/T3Code/policy.json"
  '';
}
