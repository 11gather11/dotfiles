{ username, ... }:
{
  # Homebrew configuration
  homebrew = {
    enable = true;
    onActivation = {
      cleanup = "uninstall";
      # brew keeps its trust list under $XDG_CONFIG_HOME, which activation's
      # sudo drops. Without it the `trusted` marks below land in a list that
      # brew typed into a shell never reads.
      extraEnv.XDG_CONFIG_HOME = "/Users/${username}/.config";
    };

    # Vendors' own taps, for apps that are not in homebrew-core. Homebrew 6+
    # loads nothing from them until it is trusted, so each package taken from
    # one below is marked trusted rather than the whole tap.
    taps = [
      "kamillobinski/thock"
      "kot149/tap"
      "thiloreintjes/tinybar"
      "typewhisper/tap"
    ];

    brews = [
      # zmk-layer-hud's Python wheel links against Homebrew's hidapi, and its
      # own setup installs it imperatively; declared so cleanup keeps it.
      "hidapi"
    ];

    casks = [
      "1password"
      "alt-tab"
      "bambu-studio"
      "chatgpt"
      "claude"
      "cloudflare-warp"
      "discord"
      "ghostty"
      "google-chrome"
      # xAI's agent app: its bots work on a cloud computer of their own and
      # can be started from Slack, GitHub and the phone. Updates itself.
      "grok-bot"
      "iina"
      "karabiner-elements"
      "microsoft-teams"
      "shottr"
      "slack"
      "stats"
      "steam"
      "tailscale-app"
      # A GUI that runs Claude Code and Codex threads, reachable from the iPad
      # and iPhone apps. Its policy is t3code.nix.
      "t3-code"
      # Typing sounds; taken over Klack for its importable sound packs.
      {
        name = "kamillobinski/thock/thock";
        trusted = true;
      }
      # AI agents' usage limits in the menu bar; taken over CodexBar, which
      # weighed on the machine, for being built without WebKit.
      {
        name = "thiloreintjes/tinybar/tinybar";
        trusted = true;
      }
      "tinycast"
      {
        name = "typewhisper/tap/typewhisper";
        trusted = true;
      }
      "visual-studio-code"
      "zed"
      # macOS shows only one battery per BLE keyboard, so the Ergonaut One's
      # two halves are read by this menu bar app.
      {
        name = "kot149/tap/zmk-battery-center";
        trusted = true;
      }
    ];

    masApps = {
      Xcode = 497799835;
    };
  };

  # zmk-battery-center is neither signed nor notarized, so Gatekeeper refuses
  # to open it while the download's quarantine flag is on, and its cask says to
  # clear the flag by hand. Every upgrade brings a fresh one, so it is cleared
  # on each activation, which runs after the brew bundle that installs it.
  system.activationScripts.postActivation.text = ''
    app="/Applications/zmk-battery-center.app"
    if xattr -p com.apple.quarantine "$app" >/dev/null 2>&1; then
      echo "Clearing quarantine from $app..."
      xattr -dr com.apple.quarantine "$app" || true
    fi
  '';
}
