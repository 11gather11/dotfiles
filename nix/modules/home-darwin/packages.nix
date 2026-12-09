{
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    mas

    # Switches the macOS input source from the command line. Neovim calls it to
    # drop out of kana when Space arrives as a full-width space; see
    # nvim/lua/config/keymaps.lua.
    macism

    # Keeps the Mac awake with the lid closed so unattended agents do not stall.
    (writeShellScriptBin "ka" ''
      if pmset -g | awk '$1 == "SleepDisabled" && $2 == 1 { found = 1 } END { exit !found }'; then
        echo 'Sleep is already disabled; ka leaves it alone. To lift it: sudo pmset -a disablesleep 0' >&2
        exit 1
      fi

      exec sudo /bin/sh -c '
        trap "pmset -a disablesleep 0 || exit 1" EXIT
        trap "exit 130" HUP INT TERM
        pmset -a disablesleep 1 || exit
        echo "Sleep disabled. Ctrl+C or Ctrl+D restores it; do so before closing this terminal."
        while read -r _; do :; done
      '
    '')
  ];
}
