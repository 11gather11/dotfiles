# Karabiner-Elements configuration, generated directly as JSON in the store.
#
# Only karabiner.json is linked — Karabiner writes automatic_backups and assets
# next to it, so ~/.config/karabiner has to stay a plain writable directory.
{
  pkgs,
  lib,
  config,
  ...
}:
let
  inherit (config.xdg) configHome;

  jsonFormat = pkgs.formats.json { };

  swapKey = from: to: {
    from.key_code = from;
    to = [ { key_code = to; } ];
  };

  karabinerConfig = jsonFormat.generate "karabiner.json" {
    global.show_in_menu_bar = false;
    profiles = [
      {
        name = "Default profile";
        selected = true;
        virtual_hid_keyboard = {
          country_code = 0;
          keyboard_type_v2 = "ansi";
        };
        simple_modifications = [
          (swapKey "caps_lock" "left_control")
        ];
        devices = [
          {
            identifiers.is_keyboard = true;
            simple_modifications = [
              (swapKey "backslash" "delete_or_backspace")
              (swapKey "delete_or_backspace" "backslash")
            ];
          }
        ];
        complex_modifications = {
          parameters = {
            "basic.to_if_alone_timeout_milliseconds" = 1000;
            "basic.to_if_held_down_threshold_milliseconds" = 500;
            "basic.to_delayed_action_delay_milliseconds" = 500;
            "basic.simultaneous_threshold_milliseconds" = 50;
            "mouse_motion_to_scroll.speed" = 100;
          };
          rules = [
            {
              description = "Tap Ctrl -> japanese_eisuu + ESC";
              manipulators = [
                {
                  type = "basic";
                  from = {
                    key_code = "left_control";
                    modifiers.optional = [ "any" ];
                  };
                  to = [
                    {
                      key_code = "left_control";
                      lazy = true;
                    }
                  ];
                  to_if_alone = [
                    { key_code = "japanese_eisuu"; }
                    { key_code = "escape"; }
                  ];
                }
              ];
            }
            {
              description = "Tap ESC -> japanese_eisuu + esc";
              manipulators = [
                {
                  type = "basic";
                  from.key_code = "escape";
                  to = [
                    { key_code = "japanese_eisuu"; }
                    { key_code = "escape"; }
                  ];
                }
              ];
            }
            {
              description = "Quit application by holding command-q";
              manipulators = [
                {
                  type = "basic";
                  from = {
                    key_code = "q";
                    modifiers = {
                      mandatory = [ "command" ];
                      optional = [ "caps_lock" ];
                    };
                  };
                  to_if_held_down = [
                    {
                      key_code = "q";
                      modifiers = [ "command" ];
                      repeat = false;
                    }
                  ];
                }
              ];
            }
            {
              description = "Tap CMD to toggle Kana/Eisuu";
              manipulators =
                lib.mapAttrsToList
                  (cmd: lang: {
                    type = "basic";
                    description = "Tap ${cmd} alone to switch to ${lang}";
                    from = {
                      key_code = cmd;
                      modifiers.optional = [ "any" ];
                    };
                    to = [
                      {
                        key_code = cmd;
                        lazy = true;
                      }
                    ];
                    to_if_alone = [ { key_code = lang; } ];
                  })
                  {
                    left_command = "japanese_eisuu";
                    right_command = "japanese_kana";
                  };
            }
            {
              description = "fn + h/j/k/l to arrow keys";
              manipulators =
                lib.mapAttrsToList
                  (key: arrow: {
                    type = "basic";
                    description = "Tap ${key} to ${arrow}";
                    from = {
                      key_code = key;
                      modifiers.mandatory = [ "fn" ];
                    };
                    to = [ { key_code = arrow; } ];
                  })
                  {
                    h = "left_arrow";
                    j = "down_arrow";
                    k = "up_arrow";
                    l = "right_arrow";
                  };
            }
          ];
        };
      }
    ];
  };
in
{
  xdg.configFile."karabiner/karabiner.json".source = karabinerConfig;

  home.activation.prepareKarabinerConfig = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
    # ~/.config/karabiner used to be a symlink to the dotfiles checkout, and a
    # linked directory would make home-manager write karabiner.json back into
    # the repository instead of the config directory.
    if [ -L "${configHome}/karabiner" ]; then
      $DRY_RUN_CMD rm "${configHome}/karabiner"
    fi

    # The daemon can enter an inconsistent state if the config changes while it
    # is running, which shows up as a frozen keyboard. Restart it first.
    #
    # Both spellings of the label are matched: this machine registers the agent
    # as karabiner_console_user_server, while newer Karabiner builds register
    # Karabiner-Console-User-Server, and a miss here fails silently.
    label=$(
      /bin/launchctl list \
        | ${lib.getExe pkgs.gnugrep} -o -i -m1 'org\.pqrs\.service\.agent\.karabiner[_-]console[_-]user[_-]server' \
        || true
    )
    if [ -n "$label" ]; then
      echo "Restarting Karabiner console user server before config update..."
      $DRY_RUN_CMD /bin/launchctl kickstart -k "gui/$(/usr/bin/id -u)/$label" 2>/dev/null || true
      sleep 2
    fi
  '';
}
