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
    # T3 Connect is on for the push notifications it alone delivers, and it
    # exposes this Mac through T3's Cloudflare tunnel. By default any device
    # signed in to the T3 account may connect, so whoever holds the account
    # controls the agents here; requiring approval moves that trust to the
    # devices already approved.
    settings.requireConnectDeviceApproval = {
      value = true;
      locked = true;
    };
    limits = {
      # Product events and relay traces sent to T3's services.
      telemetry = false;
      # Webhook deliveries arrive through the T3 Connect relay and start
      # agent work from outside; off until a task needs one.
      webhookTasks = false;
    };
  };

  port = 3773;

  # T3 Code's Network access listens on every interface, and on a LAN its
  # traffic is plain HTTP. The iPad and iPhone reach it over Tailscale instead
  # (Tailscale HTTPS proxies to loopback; direct tailnet traffic arrives on a
  # utun interface), so the port answers only loopback and utun, whatever the
  # app's setting says.
  firewallRules = pkgs.writeText "t3code.pf" ''
    pass in quick on lo0 proto tcp from any to any port ${toString port}
    pass in quick on utun proto tcp from any to any port ${toString port}
    block return in quick proto tcp from any to any port ${toString port}
  '';
in
{
  # Loaded under the com.apple anchor that the stock /etc/pf.conf already
  # evaluates, so the system ruleset is left untouched. `-E` enables pf with a
  # reference that keeps it on.
  launchd.daemons.t3code-firewall.serviceConfig = {
    ProgramArguments = [
      "/sbin/pfctl"
      "-E"
      "-a"
      "com.apple/t3code"
      "-f"
      "${firewallRules}"
    ];
    RunAtLoad = true;
  };

  # The policy must be writable only by administrators, so the app (and an
  # agent running under it) cannot loosen it.
  system.activationScripts.postActivation.text = ''
    mkdir -p "/Library/Application Support/T3Code"
    install -m 0644 -o root -g wheel ${policy} "/Library/Application Support/T3Code/policy.json"
  '';
}
