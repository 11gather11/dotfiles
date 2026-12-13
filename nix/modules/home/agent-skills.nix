# Agent skills for Claude Code and Codex
# https://github.com/Kyure-A/agent-skills-nix
#
# Skills are deployed to ~/.agents (standard location, which Codex reads) and
# ~/.config/claude/skills. mattpocock/skills and t3-pstack are the exceptions:
# Claude Code loads Matt's whole as a plugin, and t3-pstack loads only in the
# agents T3 Code starts.
{
  pkgs,
  lib,
  config,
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
        agent-browser =
          let
            agentBrowserBin = lib.getExe pkgs.llm-agents.agent-browser;
          in
          {
            from = "agent-browser";
            path = "agent-browser";
            packages = [ pkgs.llm-agents.agent-browser ];
            transform =
              { original, ... }:
              builtins.replaceStrings
                [
                  "Bash(npx agent-browser:*), Bash(agent-browser:*)"
                  "./agent-browser"
                ]
                [
                  "Bash(${agentBrowserBin}:*)"
                  agentBrowserBin
                ]
                original;
          };
      }
      # HyperFrames' video skills: the four in use, not the whole set.
      // lib.genAttrs [ "hyperframes" "hyperframes-cli" "hyperframes-registry" "media-use" ] (name: {
        from = "hyperframes";
        path = name;
      });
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

  # mattpocock/skills as the Claude Code plugin it ships as, not as skills
  # picked one by one. A plugin's skills are namespaced — /mattpocock-skills:tdd,
  # /mattpocock-skills:code-review — so they sit beside t3-pstack's tdd and the
  # built-in /code-review instead of fighting them for the name, and all of them
  # come, which the ask-matt router assumes. Claude Code loads a plugin
  # directory placed under skills/. The repository is the one the registry pins,
  # so skills-sources-lock still moves it.
  xdg.configFile."claude/skills/mattpocock-skills".source = registrySources.mattpocock.path;

  home.file =
    let
      mattRoot = registrySources.mattpocock.path;
      mattManifest = builtins.fromJSON (builtins.readFile "${mattRoot}/.claude-plugin/plugin.json");
    in
    # Matt's skills for Codex and agy, which have no plugins and read
    # ~/.agents/skills. Claude Code does not read that directory, so it keeps
    # the plugin alone. The set is the one the plugin manifest ships, not every
    # folder in the repository, which also holds unfinished ones.
    lib.listToAttrs (
      map (skill: {
        name = ".agents/skills/${baseNameOf skill}";
        value.source = "${mattRoot}/${skill}";
      }) mattManifest.skills
    );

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
  home.activation.installT3Pstack =
    let
      source = "${config.home.homeDirectory}/.local/state/t3-pstack/source";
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
        $DRY_RUN_CMD env -u CLAUDE_CODE_PLUGIN_DIRS \
          PATH="${config.home.profileDirectory}/bin:$PATH" \
          CLAUDE_CONFIG_DIR="${config.home.sessionVariables.CLAUDE_CONFIG_DIR}" \
          CODEX_HOME="${config.home.sessionVariables.CODEX_HOME}" \
          ${lib.getExe pkgs.nodejs} ${source}/tools/install.mjs install --source ${source} ||
          echo "t3-pstack: install incomplete; see the checks above" >&2
      '';
}
