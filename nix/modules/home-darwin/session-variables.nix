# home.sessionVariables reach the shells through hm-session-vars.sh, which an
# application started from the Dock or Finder never sources. Anything such an
# application starts inherits the launchd session's environment instead, so a
# variable declared for the shells was missing there: an agent T3 Code starts
# would run without CLAUDE_CONFIG_DIR, and Claude Code come up logged out
# against an empty ~/.claude.
#
# This publishes every declared variable to the launchd session at login, so a
# module declaring one does not also have to know that GUI processes exist.
# Already running processes keep the environment they started with; an
# application picks a change up on its next start.
{
  pkgs,
  lib,
  config,
  ...
}:
let
  # launchd stores a value as given and never expands it, so one written in
  # terms of another variable ($TERMINFO_DIRS, prepended to itself) would arrive
  # as that literal text. Those stay shell-only.
  literal = lib.filterAttrs (_: v: !lib.hasInfix "$" (toString v)) config.home.sessionVariables;

  publish = pkgs.writeShellScript "publish-session-variables" (
    lib.concatStrings (
      lib.mapAttrsToList (
        name: value:
        "/bin/launchctl setenv ${lib.escapeShellArg name} ${lib.escapeShellArg (toString value)}\n"
      ) literal
      ++ map (app: "/usr/bin/open -g -a ${lib.escapeShellArg app}\n") config.dotfiles.loginApps
    )
  );
in
{
  options.dotfiles.loginApps = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    example = [ "Tinybar" ];
    description = ''
      Applications to open at login, by name as `open -a` takes it, once the
      session variables are published. launchd agents and macOS login items
      start in no defined order, so an app left to its own launch at login
      can come up before them and keep that environment until it restarts.
      Its own launch-at-login setting has to stay off.
    '';
  };

  config = {
    # 1Password SSH Agent socket and login shell, published to launchd alongside
    # the rest of home.sessionVariables so GUI apps and agents started from them
    # pick up both without waiting for a macOS logout.
    home.sessionVariables = {
      SSH_AUTH_SOCK = "${config.home.homeDirectory}/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock";
      SHELL = lib.getExe pkgs.zsh;
    };

    # home-manager reloads an agent whose plist changed, and the script's store
    # path is in the plist, so a changed variable is published by the switch that
    # changes it, not only at the next login.
    launchd.agents.session-variables = {
      enable = true;
      config = {
        ProgramArguments = [ "${publish}" ];
        RunAtLoad = true;
      };
    };
  };
}
