{ pkgs, username, ... }:
let
  zshPath = pkgs.lib.getExe pkgs.zsh;

  # Symbolic hotkeys turned off, by id, with the key each one is bound to
  # (character, key code, modifier mask), as System Settings writes it.
  disabledSymbolicHotkeys = {
    # ctrl+space, "select the previous input source"
    "60" = [
      32
      49
      262144
    ];
    # cmd+space, "show Spotlight search"
    "64" = [
      65535
      49
      1048576
    ];
    # cmd+shift+3, "save picture of screen as a file"
    "28" = [
      51
      20
      1179648
    ];
    # cmd+shift+4, "save picture of selected area as a file"
    "30" = [
      52
      21
      1179648
    ];
  };

  disableSymbolicHotkey = id: parameters: ''
    launchctl asuser "$(id -u -- ${username})" sudo --user=${username} -- \
      defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add ${id} \
      '<dict><key>enabled</key><false/><key>value</key><dict><key>parameters</key><array>${
        pkgs.lib.concatMapStrings (n: "<integer>${toString n}</integer>") parameters
      }</array><key>type</key><string>standard</string></dict></dict>' || true
  '';
in
{
  system = {
    # Homebrew's analytics opt-out, for the path the environment variable cannot
    # reach. `brew bundle` runs from this same activation script under
    # `sudo --preserve-env=PATH`, which drops every variable except PATH and the
    # one HOMEBREW_NO_AUTO_UPDATE it re-adds by hand. So the
    # home.sessionVariables entry in home-darwin/homebrew.nix covers brew typed
    # into a shell, but not the invocation that runs on every switch — and the
    # git hooks make that every commit.
    #
    # `brew analytics off` writes homebrew.analyticsdisabled into the Homebrew
    # repository's own git config, which survives having the environment
    # stripped. preActivation rather than postActivation because the homebrew
    # step runs immediately before postActivation: this way the setting is in
    # place before the bundle it needs to affect. Guarded so an ordinary switch
    # does not shell out to brew for a setting that is already there.
    #
    # --set-home for the same reason nix-darwin's own bundle line carries it:
    # activation runs as root, and brew aborts during startup when HOME is
    # root's rather than the user's. Without it this exits 1 into the `|| true`
    # and the opt-out silently never happens.
    #
    # Rosetta 2 is installed here too, for casks that still ship x86_64 only.
    # preActivation for the same ordering reason: it has to be there before the
    # bundle installs anything that needs it. macOS has no declarative switch
    # for it, and softwareupdate goes to the network every time it is asked, so
    # the runtime's presence is checked first.
    activationScripts.preActivation.text = ''
      if [ ! -e /Library/Apple/usr/libexec/oah/libRosettaRuntime ]; then
        echo "Installing Rosetta 2..."
        softwareupdate --install-rosetta --agree-to-license || true
      fi

      # The check runs as the user too: /opt/homebrew is the user's, and git run
      # as root refuses a repository another user owns (safe.directory), so it
      # answered "not a repository" and brew ran on every switch.
      if [ -x /opt/homebrew/bin/brew ] \
        && [ "$(sudo --user=${username} /usr/bin/git -C /opt/homebrew config --local --get homebrew.analyticsdisabled || true)" != "true" ]; then
        echo "Disabling Homebrew analytics..."
        sudo --user=${username} --set-home /opt/homebrew/bin/brew analytics off || true
      fi
    '';

    # Set the login shell, and release ctrl+space, cmd+space, and cmd+shift+3/4 from macOS.
    #
    # Zed and VS Code trigger completion on ctrl+space, and macOS takes it first
    # for "select the previous input source" (symbolic hotkey 60). Nothing is
    # lost by turning that off: Karabiner switches kana and eisuu on a tap of
    # cmd instead.
    # cmd+space opens Tinycast (home-darwin/tinycast.nix) in place of
    # Spotlight (64).
    # cmd+shift+3 and cmd+shift+4 are freed for Shottr (28, 30); cmd+shift+5
    # stays with macOS for the recording toolbar.
    #
    # -dict-add rather than CustomUserPreferences. nix-darwin writes a custom
    # preference with `defaults write <domain> <key> <plist>`, which replaces
    # the whole AppleSymbolicHotKeys dictionary — twenty-seven entries today —
    # with the one declared here, resetting every other shortcut changed in
    # System Settings. activateSettings applies it without a logout.
    activationScripts.postActivation.text = ''
      echo "Setting login shell to zsh..."
      sudo chsh -s ${zshPath} ${username} || true

      echo "Releasing reserved macOS hotkeys..."
      ${pkgs.lib.concatStrings (pkgs.lib.mapAttrsToList disableSymbolicHotkey disabledSymbolicHotkeys)}
      launchctl asuser "$(id -u -- ${username})" sudo --user=${username} -- \
        /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u || true
    '';

    # macOS system defaults
  };
}
