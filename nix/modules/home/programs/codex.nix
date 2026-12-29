{
  pkgs,
  lib,
  config,
  helpers,
  ...
}:
let
  inherit (helpers) agentModels;
  mergeConfig = helpers.mergeConfig pkgs;

  # $CODEX_HOME is the canonical directory holding config.toml, AGENTS.md and
  # session state; the XDG path is kept as a symlink to it for compatibility.
  codexHomeDir = "${config.home.homeDirectory}/.codex";
  codexXdgDir = "${config.xdg.configHome}/codex";

  # Codex reads no `@` imports, so it gets the global instructions inlined,
  # with codex/AGENTS.md, which only Codex needs, at the end.
  agentsMdText = helpers.globalInstructions [ (builtins.readFile ../../../../codex/AGENTS.md) ];

  tomlFormat = pkgs.formats.toml { };

  # The hooks Codex runs, the same ones Claude Code and agy run. Owned whole:
  # nothing else here writes this file, and trust lives in config.toml.
  suikoLint = "${lib.getExe (helpers.suikoLint pkgs)} codex";
  hooksJson = (pkgs.formats.json { }).generate "codex-hooks.json" {
    hooks.PostToolUse = [
      {
        matcher = "apply_patch";
        hooks = [
          {
            type = "command";
            command = suikoLint;
            timeout = 30;
          }
        ];
      }
    ];
  };

  settings = {
    # Codex only runs hooks when this is on. The trust recorded under [hooks.state] is Codex's own state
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
      # whichever session started it, so a hook reading its terminal's
      # environment sees every Codex session as the first one's. `codex agents` and `codex queue`
      # need the shared server and stop working without it.
      daemon_auto_start = false;
    };

    agents = {
      max_concurrent_threads_per_session = 100;
      # The same model and depth the lead runs: a subagent reads the code the
      # review is built on, and what it misses the lead never sees.
      default_subagent_model = agentModels.codex;
      default_subagent_reasoning_effort = agentModels.effort;
    };

    # Usage analytics and feedback uploads off, as for Claude Code: Codex runs
    # against the work checkout too, and nothing beyond the conversation needs
    # to leave.
    analytics.enabled = false;
    feedback.enabled = false;

    # Keep all local history without a byte cap (max_bytes left unset).
    history.persistence = "save-all";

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

    # Codex is one of the three agents T3 switches between, and the reviewer
    # for what Claude writes. GPT-6.3 Astra is the flagship with no 6.3 Sol
    # beside it; 6.2, Sol included, was rejected for breaking code it touched.
    model = agentModels.codex;
    # auto_review requires the on-request approval policy
    approval_policy = "on-request";
    approvals_reviewer = "auto_review";
    # Measured from this machine's own session logs, reasoning tokens per turn:
    # max 50,282, xhigh about half of that, high 1,953. The depth bought there
    # is what a weaker model needs to keep up; on Astra the base model carries
    # more of it, so the default is medium, the level OpenAI gives Astra as
    # its starting point, and `/model` raises it for the work that asks. Those
    # numbers were 5.6 Sol's, and levels do not map across generations.
    model_reasoning_effort = agentModels.effort;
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
    # zsh environment declared by these dotfiles.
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
  # approver does not stop a Codex worker each time it asks another vendor
  # for a review. Codex splits a `zsh -lc '…'` script into its commands and checks
  # each one, so these need no form for the wrapped call.
  execRules = pkgs.writeText "codex-nix.rules" ''
    prefix_rule(pattern = ["claude-review-run"], decision = "allow")
    prefix_rule(pattern = ["gemini-review-run"], decision = "allow")
    prefix_rule(
        pattern = ["git", "add", ["-A", "--all", ".", "-u", "--update"]],
        decision = "forbidden",
        justification = "Stage explicit paths: git add <path> ...",
    )
    prefix_rule(
        pattern = ["git", "commit", ["-a", "--all", "-am", "-qam"]],
        decision = "forbidden",
        justification = "Stage explicit paths, then commit from the index.",
    )
  '';
in
{
  home = {
    packages = [
      pkgs.llm-agents.codex
    ];

    sessionVariables = {
      CODEX_HOME = codexHomeDir;
    };

    activation = {
      # Keep the XDG path working as a symlink to the canonical $CODEX_HOME.
      # Refuse to replace a real directory so existing data is never clobbered
      # when the migration has not been performed yet.
      linkCodexXdgDir = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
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
      # would be trusted too, which is what the mechanism exists to prevent. The
      # hooks declared below are trusted through Codex itself instead, and only
      # while their command is the store path this switch wrote.
      writeCodexConfig = lib.hm.dag.entryAfter [ "linkCodexXdgDir" ] ''
        $DRY_RUN_CMD ${mergeConfig} "${codexHomeDir}/config.toml" ${tomlFormat.generate "codex-config" settings}
        chmod 644 "${codexHomeDir}/config.toml"
        # A real file, not a home.file symlink: Codex skips symlinks in rules/
        # (codex-cli 0.169.0). Not default.rules, which Codex rewrites itself
        # when a command is allowed for good at the prompt.
        $DRY_RUN_CMD install -D -m644 ${execRules} "${codexHomeDir}/rules/nix.rules"
      '';

      # T3's Codex sessions never show the trust prompt, and an untrusted hook
      # never runs, so the trust is written the way the prompt writes it.
      writeCodexHooks = lib.hm.dag.entryAfter [ "writeCodexConfig" ] ''
        $DRY_RUN_CMD install -m644 ${hooksJson} "${codexHomeDir}/hooks.json"
        CODEX_HOME="${codexHomeDir}" $DRY_RUN_CMD ${lib.getExe pkgs.nodejs} ${./codex-trust-hooks.mjs} \
          ${lib.getExe pkgs.llm-agents.codex} "${codexHomeDir}/hooks.json" ${lib.escapeShellArg suikoLint} ||
          echo "codex hooks: not trusted; Codex will not run them until the next switch" >&2
      '';
    };

    file."${codexHomeDir}/AGENTS.md".text = agentsMdText;
  };
}
