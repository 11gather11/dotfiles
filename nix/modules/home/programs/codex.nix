{
  pkgs,
  lib,
  config,
  helpers,
  ...
}:
let
  mergeConfig = helpers.mergeConfig pkgs;

  # $CODEX_HOME is the canonical directory holding config.toml, AGENTS.md and
  # session state; the XDG path is kept as a symlink to it for compatibility.
  codexHomeDir = "${config.home.homeDirectory}/.codex";
  codexXdgDir = "${config.xdg.configHome}/codex";

  # agents/AGENTS.md is the global instructions every agent shares; Claude
  # Code reads it as its CLAUDE.md, imports and all. Codex has no import
  # mechanism, so its AGENTS.md is generated at switch time: the `@` imports,
  # which only Claude Code resolves, are dropped and the fragments they name
  # appended in the same order, then codex/AGENTS.md, which only Codex needs.
  # Edits therefore reach Codex only after nix run .#switch.
  sharedImportPrefix = "@~/.config/claude/shared/";
  globalLines = lib.splitString "\n" (builtins.readFile ../../../../agents/AGENTS.md);
  isSharedImport = lib.hasPrefix sharedImportPrefix;
  sharedFragments = map (
    line: ../../../../agents/shared + "/${lib.removePrefix sharedImportPrefix line}"
  ) (lib.filter isSharedImport globalLines);
  # Each import sits in its own paragraph, so removing them leaves runs of
  # blank lines; each run becomes one.
  globalText = lib.concatStringsSep "\n" (
    lib.foldl' (
      acc: line: if line == "" && acc != [ ] && lib.last acc == "" then acc else acc ++ [ line ]
    ) [ ] (lib.filter (line: !isSharedImport line) globalLines)
  );
  agentsMdText = lib.concatStringsSep "\n" (
    [ globalText ]
    ++ map builtins.readFile sharedFragments
    ++ [ (builtins.readFile ../../../../codex/AGENTS.md) ]
  );

  tomlFormat = pkgs.formats.toml { };
  jsonFormat = pkgs.formats.json { };

  # The same PR gate Claude Code's hook runs, from the other side: what a Codex
  # session opens a PR from is code Codex wrote, so the review it needs is
  # Claude's (claude-review-run). Merged into hooks.json, which herdr's
  # integration writes its SessionStart hook into.
  #
  # Called through the profile, not its store path. Codex trusts a hook by a
  # hash of its command text and skips a hook whose hash changed until it is
  # trusted again, without a word under `codex exec`. A store path changes
  # whenever the script or any of its tools does, so every flake update turned
  # the gate off for the harness's Codex workers.
  reviewGate = helpers.codexReviewGate pkgs;
  hooks.hooks.PreToolUse = [
    {
      matcher = "Bash";
      hooks = [
        {
          type = "command";
          command = "${config.home.profileDirectory}/bin/${reviewGate.meta.mainProgram} check --author codex";
        }
      ];
    }
  ];

  settings = {
    # Codex only runs hooks when this is on, and herdr's integration turns it
    # on by editing config.toml — which this module regenerates on every
    # switch, so the setting lasted until the next one. The hook itself lives
    # in ~/.codex/hooks.json, which nothing here writes, so only this needed
    # declaring. The trust recorded under [hooks.state] is Codex's own state
    # and is not declared: trusting a hook is a decision to make at the prompt.
    # `codex features list` reports goals and multi_agent as already on and
    # memories as off; all three are named here so the set does not change
    # under this configuration when a default does.
    features = {
      hooks = true;
      # Thread objectives, kept in ~/.codex/goals_1.sqlite.
      goals = true;
      # Notes carried between sessions, kept in ~/.codex/memories.
      memories = true;
      # Subagents, which the agents block below configures.
      multi_agent = true;
      # Hooks run inside the shared app-server with the environment of
      # whichever session started it, so herdr's hooks saw every
      # Codex session as the first one's pane. `codex agents` and `codex queue`
      # need the shared server and stop working without it.
      daemon_auto_start = false;
    };

    agents = {
      max_concurrent_threads_per_session = 100;
      # The same model and depth the lead runs: a subagent reads the code the
      # review is built on, and what it misses the lead never sees. Sol carries
      # the depth that max used to buy on a weaker model, and these run up to a
      # hundred at a time.
      default_subagent_model = "gpt-6.2-sol";
      default_subagent_reasoning_effort = "medium";
    };

    # Usage analytics and feedback uploads off, as for Claude Code: Codex runs
    # against the work checkout too, and nothing beyond the conversation needs
    # to leave.
    analytics.enabled = false;
    feedback.enabled = false;

    # The ChatGPT desktop app, installed as a cask here, reads these.
    desktop = {
      preventSleepWhileRunning = true;
      "show-context-window-usage" = true;
      "hotkey-window-projectless-default-enabled" = false;
      "enabled-reasoning-efforts" = [
        "low"
        "medium"
        "high"
        "xhigh"
        "ultra"
        "max"
      ];
    };

    # Codex here is mostly a reviewer, and a review misses what the model
    # cannot see. Luna is the cheap-and-fast tier, which the previous plan was
    # the reason for; Sol is the workhorse tier above it, and the plan no
    # longer makes that the deciding factor. GPT-6.2 Sol comes within half a
    # point of 6.2 Astra on Cognition's FrontierCode 2.0 at about a fifth of
    # the cost, at 6.1 Sol's price, and its system card reports fewer factual
    # errors than 6 Astra — the kind a reviewer's finding cannot afford.
    model = "gpt-6.2-sol";
    # auto_review requires the on-request approval policy
    approval_policy = "on-request";
    approvals_reviewer = "auto_review";
    # Measured from this machine's own session logs, reasoning tokens per turn:
    # max 50,282, xhigh about half of that, high 1,953. The depth bought there
    # is what a weaker model needs to keep up; on Sol the base model carries
    # more of it, so the default is medium, the level OpenAI gives Sol as its
    # starting point, and `/model` raises it for the work that asks. Those
    # numbers were 5.6 Sol's, and levels do not map across generations.
    model_reasoning_effort = "medium";
    # The fast tier buys 1.5x speed for higher usage. What Codex does here runs
    # in the background — reviews take minutes either way — so the usage goes
    # into reasoning above instead. fast_default_opt_out declines Codex's offer
    # to make the fast tier the default again.
    service_tier = "standard";
    notice.fast_default_opt_out = true;
    personality = "pragmatic";
    web_search_request = true;
    # Read where a repository has no AGENTS.md. CLAUDE.local.md is the
    # untracked notes the work checkout keeps for Claude Code, which Codex
    # otherwise never saw.
    project_doc_fallback_filenames = [
      "CLAUDE.md"
      "CLAUDE.local.md"
    ];
    # Let Codex launch the configured login shell so commands run in the
    # fish-based environment declared by these dotfiles.
    allow_login_shell = true;
    # Source the shell profile so GUI-launched sessions inherit the same env.
    experimental_use_profile = true;

    plugins."github@openai-curated" = {
      enabled = true;
    };
    # Reviews here go through the review-loop skill and the PR review gate,
    # which decide what Codex is shown and how its findings come back. The
    # bundled plugin would be a second, unconfigured way in.
    plugins."code-review@openai-bundled" = {
      enabled = false;
    };

    tui.status_line = [
      "model-with-reasoning"
      "context-used"
      "five-hour-limit"
      "weekly-limit"
    ];
  };

  # Commands the owner has decided always to allow, so the auto_review
  # approver does not stop a Codex worker each time it asks Claude for a
  # review. Codex splits a `zsh -lc '…'` script into its commands and checks
  # each one, so these need no form for the wrapped call.
  execRules = pkgs.writeText "codex-nix.rules" ''
    prefix_rule(
        pattern = [
            "gh-nix", "nix", "shell", "nixpkgs#nushell", "--command",
            "${config.home.homeDirectory}/.config/claude/skills/issue-harness/scripts/review.nu",
            "--by", "claude",
        ],
        decision = "allow",
        justification = "Owner-approved: send the diff to Claude for code review",
    )
    prefix_rule(pattern = ["claude-review-run"], decision = "allow")
  '';
in
{
  home = {
    packages = [
      pkgs.llm-agents.codex
      reviewGate
    ];

    sessionVariables = {
      CODEX_HOME = codexHomeDir;
    };

    # Keep the XDG path working as a symlink to the canonical $CODEX_HOME.
    # Refuse to replace a real directory so existing data is never clobbered
    # when the migration has not been performed yet.
    activation.linkCodexXdgDir = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if [ -e "${codexXdgDir}" ] && [ ! -L "${codexXdgDir}" ]; then
        echo "Refusing to replace non-symlink ${codexXdgDir}" >&2
        exit 1
      fi

      mkdir -p "${codexHomeDir}" "$(dirname "${codexXdgDir}")"
      ln -sfn "${codexHomeDir}" "${codexXdgDir}"
    '';

    # Merged rather than generated whole: Codex writes into this same file. It
    # records [hooks.state] when a hook is trusted at the prompt — the hash of
    # the file it agreed to run — and the desktop app stores its plugin and MCP
    # wiring here too. Rewriting the file erased all of that, and the hook
    # prompt came back on every switch.
    #
    # Those keys are kept, not declared. Writing a hook's hash from here would
    # mean a hook is trusted because this file says so, and a changed hook
    # would be trusted too, which is what the mechanism exists to prevent.
    activation.writeCodexConfig = lib.hm.dag.entryAfter [ "linkCodexXdgDir" ] ''
      $DRY_RUN_CMD ${mergeConfig} "${codexHomeDir}/config.toml" ${tomlFormat.generate "codex-config" settings}
      chmod 644 "${codexHomeDir}/config.toml"
      # A real file, not a home.file symlink: Codex skips symlinks in rules/
      # (codex-cli 0.169.0). Not default.rules, which Codex rewrites itself
      # when a command is allowed for good at the prompt.
      $DRY_RUN_CMD install -D -m644 ${execRules} "${codexHomeDir}/rules/nix.rules"
      # Codex asks once to trust a hook it has not run before, and again when
      # its command changes: the gate's store path changes with each build of it.
      $DRY_RUN_CMD ${mergeConfig} "${codexHomeDir}/hooks.json" ${jsonFormat.generate "codex-hooks.json" hooks}
    '';

    file."${codexHomeDir}/AGENTS.md".text = agentsMdText;
  };
}
