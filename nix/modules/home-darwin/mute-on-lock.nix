{ config, pkgs, ... }:
let
  # ac-awake.nix keeps the Mac running while it is locked, so agents finishing
  # overnight would otherwise play their completion sounds. A user agent rather
  # than a daemon, because the lock notifications reach only the login session.
  muteOnLock = pkgs.runCommandCC "mute-on-lock" { } ''
    mkdir -p $out/bin
    $CC -Wall -Wextra -Werror -O2 \
      -framework CoreAudio -framework CoreFoundation -framework CoreGraphics \
      ${./mute-on-lock.c} -o $out/bin/mute-on-lock
  '';
in
{
  launchd.agents.mute-on-lock = {
    enable = true;
    config = {
      ProgramArguments = [ "${muteOnLock}/bin/mute-on-lock" ];
      RunAtLoad = true;
      KeepAlive = true;
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/mute-on-lock.log";
    };
  };
}
