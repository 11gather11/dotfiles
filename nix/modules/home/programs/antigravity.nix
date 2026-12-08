{
  pkgs,
  lib,
  config,
  helpers,
  ...
}:
let
  jsonFormat = pkgs.formats.json { };

  agySettings = "${config.home.homeDirectory}/.gemini/antigravity-cli/settings.json";

  # Only the keys this file owns, in the form agy's own /config writes them.
  # Everything else in settings.json — the trusted workspaces, anything set
  # from /config later — is left as agy wrote it.
  settings = {
    # agy's terminal sandbox cannot run anything here. Its Seatbelt profile
    # denies everything and then allows reads and execs under a built-in list —
    # /Applications, /opt/homebrew, the system paths — with no setting to add
    # to it, and every shell and tool on this machine lives in /nix/store. The
    # shell itself fails to start, so under proceed-in-sandbox every command
    # fell through to an approval prompt.
    enableTerminalSandbox = false;

    # So commands ask, as Claude Code does for what its classifier stops, and
    # the ones that only read go through unasked. A rule matches a command line
    # by prefix and never a chained one: `git status && ...` still asks.
    toolPermission = "request-review";
    # The list is owned whole: rules added from agy's own prompts are replaced
    # at the next switch, so a rule worth keeping belongs here.
    permissions.allow = map (command: "command(${command})") [
      "rg"
      "fd"
      "ls"
      "eza"
      "bat"
      "cat"
      "head"
      "tail"
      "wc"
      "jq"
      "git status"
      "git diff"
      "git log"
      "git show"
      "git blame"
    ];
  };

  # settings.json cannot be generated whole: agy records the workspaces it has
  # been trusted in into the same file, and overwriting it would ask again in
  # every one after each switch.
  mergeConfig = helpers.mergeConfig pkgs;
in
{
  home = {
    # Google's Antigravity agent in the terminal, as `agy`. From llm-agents
    # rather than nixpkgs, which carries the same CLI several releases behind.
    packages = [ pkgs.llm-agents.antigravity-cli ];

    # agy reads AGENTS.md only in the project; its user-level file is GEMINI.md.
    file.".gemini/GEMINI.md".text = helpers.globalInstructions [ ];
    # agy reads ~/.agents/skills on its own, but T3 Code starts it with a
    # profile of its own and links in only ~/.gemini's config/skills and
    # antigravity-cli/skills, so in T3 the skills come through here. agy
    # outside T3 still lists each skill once.
    file.".gemini/config/skills".source =
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.agents/skills";

    activation.writeAgySettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      $DRY_RUN_CMD ${mergeConfig} ${lib.escapeShellArg agySettings} ${jsonFormat.generate "agy-settings.json" settings}
    '';
  };
}
