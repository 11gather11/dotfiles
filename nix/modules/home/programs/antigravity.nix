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
    # As Claude Code's defaultMode and Codex's auto_review: routine actions go
    # through and a model's review decides the rest.
    agentMode = "auto";

    # The commands that go through unasked wherever agy would ask, and the
    # whole of what gemini-review-run's plan-mode reviewer may run: a headless
    # run denies the rest. A rule matches a command line by prefix and never a
    # chained one: `git status && ...` still asks.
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

    # agy reads AGENTS.md only in the project; its user-level file is GEMINI.md,
    # with antigravity/GEMINI.md, which only agy needs, at the end.
    file.".gemini/GEMINI.md".text = helpers.globalInstructions [
      (builtins.readFile ../../../../antigravity/GEMINI.md)
    ];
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
