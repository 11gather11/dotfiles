# Agent skills for Claude Code and Codex
# https://github.com/Kyure-A/agent-skills-nix
#
# Skills are deployed to ~/.agents (standard location, which Codex reads) and
# ~/.config/claude/skills. t3-pstack is the exception: it loads only in the
# agents T3 Code starts.
{
  pkgs,
  lib,
  config,
  helpers,
  inputs,
  local-skills,
  ...
}:
let
  # External skill repositories are pinned in registry/sources/*.nix rather than
  # as flake inputs: `nix run .#skills-sources-lock` re-resolves them into
  # registry/sources.lock.json, so a skill update no longer moves flake.lock and
  # the update bot no longer opens a PR per skill repository. Each manifest
  # carries its own subdir and idPrefix, which is why the sources below are only
  # the ones that come from a package or from this repository.
  registrySources = inputs.agent-skills.lib.agent-skills.sourcesFromLock {
    manifestsDir = ../../../registry/sources;
    lockFile = ../../../registry/sources.lock.json;
  };

  t3Pstack = registrySources."t3-pstack".path;
  t3Models =
    let
      inherit (helpers.agentModels) effort;
      codex = "codex/${helpers.agentModels.codex} reasoningEffort=${effort}";
      claude = "claudeAgent/${helpers.agentModels.claude} effort=${effort}";
      gemini = "antigravity/${helpers.agentModels.gemini} thought_level=${effort}";
      budget =
        {
          medium = "small";
          high = "medium";
          xhigh = "large";
        }
        .${effort};
    in
    pkgs.writeText "t3-pstack-models.md" ''
      # defaults: 3
      # budget: ${budget} (${effort})
      feature, refactoring: inherit-parent
      bug-fix: inherit-parent
      perf-issue: inherit-parent
      hillclimb: inherit-parent
      judgment and prose: inherit-parent
      arena runners: ${claude}, ${gemini}
      arena cross-judge pool: ${codex}, ${claude}, ${gemini}
      swarm workers: ${codex}
      interrogate reviewers: ${codex}, ${gemini}
      session hook: on
    '';
in
{
  programs.agent-skills = {
    enable = true;

    # Pinned sources come from the registry; the one path is this repository.
    sources = registrySources // {
      # Local: skills from this dotfiles repo
      local = {
        path = local-skills;
        subdir = "agents/skills";
      };
    };

    skills = {
      # Enable all local skills
      enableAll = [ "local" ];

      # Flat names, because Claude Code reads the directories directly under
      # its skills directory and nothing below them. An id with a `/` in it —
      # which the source's idPrefix produces and the module happily lays out —
      # nests them one level down, where they are simply never found.
      explicit = {
        # grill-me only calls grilling, so the two come together.
        grill-me = {
          from = "mattpocock";
          path = "productivity/grill-me";
        };
        grilling = {
          from = "mattpocock";
          path = "productivity/grilling";
        };

        agent-browser =
          let
            agentBrowserBin = lib.getExe pkgs.llm-agents.agent-browser;
            rewrite =
              from: to: text:
              if lib.hasInfix from text then
                builtins.replaceStrings [ from ] [ to ] text
              else
                throw "agent-browser skill: '${from}' not found; upstream's SKILL.md changed, so update the transform";
          in
          {
            from = "agent-browser";
            path = "agent-browser";
            # No `packages`: with it, the module rewrites every command name to
            # ./agent-browser, which resolves only inside the skill's directory.
            transform =
              { original, ... }:
              lib.pipe original [
                (rewrite " Prefer agent-browser over any built-in browser automation or web tools." "")
                (rewrite "Install: `npm i -g agent-browser && agent-browser install`\n\n" "")
                (rewrite "Bash(agent-browser:*)" "Bash(${agentBrowserBin}:*)")
                (rewrite "`agent-browser`" "`${agentBrowserBin}`")
                (rewrite "agent-browser skills " "${agentBrowserBin} skills ")
              ];
          };
      };
    };

    # Deploy to standard skills directories
    targets = {
      # Standard ~/.agents/skills directory
      agents = {
        dest = ".agents/skills";
        structure = "link";
      };
      # Claude Code user config
      claude = {
        dest = ".config/claude/skills";
        structure = "link";
      };
    };
  };

  home = {
    # t3-pstack: poteto's pstack with its Cursor mechanics rewritten for T3
    # Code, so its subagents, panels and PR watches run as T3 child threads on
    # any provider, and reviews can go to another vendor's model. It works only
    # inside T3, and loads only in the agents T3 starts: t3code.nix points each
    # provider instance at it. The upstream installer lays it out for each of
    # them, Codex's marketplace install and trusted hook and agy's profile copy
    # included, from the pinned source with no fetch, and a second run changes
    # nothing. It never writes T3's settings, so it runs after they are merged.
    #
    # The source it is given is a writable copy at a fixed path, not the store
    # path. The installer copies agy's plugin with the source's permissions and
    # then writes into the copy, which fails on read-only store files. And Codex
    # records the path as its marketplace's source: the installer leaves a
    # marketplace whose source moved as someone else's, so a store path that
    # changes with each release would leave Codex on the old one.
    #
    # CLAUDE_CODE_PLUGIN_DIRS is T3's to set for its own Claude; a switch run
    # from a T3 thread inherits it, and the installer refuses it as a leak.
    activation.installT3Pstack =
      let
        source = "${config.home.homeDirectory}/.local/state/t3-pstack/source";
        modelsDir = "${config.xdg.configHome}/t3-pstack";
      in
      lib.hm.dag.entryAfter
        [
          "linkGeneration"
          "writeCodexConfig"
          "writeT3codeSettings"
        ]
        ''
          $DRY_RUN_CMD rm -rf ${source}
          $DRY_RUN_CMD mkdir -p "$(dirname ${source})"
          $DRY_RUN_CMD cp -R ${t3Pstack} ${source}
          $DRY_RUN_CMD chmod -R u+w ${source}
          $DRY_RUN_CMD mkdir -p "${modelsDir}"
          $DRY_RUN_CMD install -m644 ${t3Models} "${modelsDir}/models.md"
          $DRY_RUN_CMD env -u CLAUDE_CODE_PLUGIN_DIRS \
            PATH="${config.home.profileDirectory}/bin:$PATH" \
            CLAUDE_CONFIG_DIR="${config.home.sessionVariables.CLAUDE_CONFIG_DIR}" \
            CODEX_HOME="${config.home.sessionVariables.CODEX_HOME}" \
            ${lib.getExe pkgs.nodejs} ${source}/tools/install.mjs install --source ${source} ||
            echo "t3-pstack: install incomplete; see the checks above" >&2
        '';
  };
}
