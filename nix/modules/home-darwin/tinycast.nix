{ pkgs, lib, ... }:
let
  domain = "com.abueammar.tinycast";

  # Tinycast launches commands with launchd's PATH, so the HUD is called by its
  # full path. The HUD itself is installed imperatively by zmk-layer-hud.
  toggleKeymapHud = pkgs.writeShellApplication {
    name = "toggle-keymap-hud";
    text = ''
      hud="$HOME/.local/bin/zmk-layer-hud"
      panel="$HOME/.local/share/zmk-layer-hud/host/macos/panel.py"

      if pgrep -f "$panel" >/dev/null; then
        pkill -f "$panel" || true
        # The panel handles SIGTERM only when its Cocoa run loop next wakes, which may be never
        for _ in 1 2 3 4; do
          pgrep -f "$panel" >/dev/null || break
          sleep 0.5
        done
        pkill -KILL -f "$panel" || true
        echo "Keymap HUD hidden"
      else
        "$hud" start >/dev/null 2>&1
        echo "Keymap HUD shown"
      fi
    '';
  };

  # The fields of Tinycast's CustomCommand. A fixed id keeps the command's
  # hotkey binding and ranking across switches.
  customCommands = [
    {
      id = "A85BD6E3-31D6-4CBC-B48A-F91FC5C66A20";
      name = "Toggle Keymap HUD";
      command = lib.getExe toggleKeymapHud;
      iconSymbol = "keyboard";
    }
  ];

  # ⌘Space, in Carbon's terms: cmdKey and kVK_Space.
  togglePaletteHotkey = builtins.toJSON {
    combo._0 = {
      carbonModifiers = 256;
      carbonKeyCode = 49;
    };
  };

  customCommandsFile = pkgs.writeText "tinycast-custom-commands.json" (
    builtins.toJSON customCommands
  );
in
{
  # Written key by key: home-manager's targets.darwin.defaults runs
  # `defaults import`, which replaces the whole domain and would drop what
  # the app stores beside these keys. customCommands is JSON stored as Data,
  # which `defaults write` takes only as hex. The app reads both at launch.
  home.activation.writeTinycastSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run /usr/bin/defaults write ${domain} hotkey.togglePalette -string ${lib.escapeShellArg togglePaletteHotkey}
    run /usr/bin/defaults write ${domain} customCommands -data "$(/usr/bin/od -An -v -tx1 ${customCommandsFile} | /usr/bin/tr -d ' \n')"
  '';

  # Tinycast's own launch-at-login registers through SMAppService, which no
  # file declares.
  launchd.agents.tinycast = {
    enable = true;
    config = {
      ProgramArguments = [
        "/usr/bin/open"
        "-g"
        "-a"
        "Tinycast"
      ];
      RunAtLoad = true;
    };
  };
}
