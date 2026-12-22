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

  mattRoot = registrySources.mattpocock.path;
  mattManifest = builtins.fromJSON (builtins.readFile "${mattRoot}/.claude-plugin/plugin.json");
  # Matt's plugin in agy's form: its manifest, and the skills the Claude Code
  # manifest ships, not every folder in the repository, which also holds
  # unfinished ones.
  mattAgy = pkgs.runCommand "mattpocock-skills-antigravity" { } (
    ''
      mkdir -p $out/.antigravity-plugin $out/skills
      cp ${
        pkgs.writeText "plugin.json" (
          builtins.toJSON {
            inherit (mattManifest) name version description;
            displayName = "Matt Pocock's skills";
          }
        )
      } $out/.antigravity-plugin/plugin.json
    ''
    + lib.concatMapStrings (skill: "cp -r ${mattRoot}/${skill} $out/skills/\n") mattManifest.skills
  );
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
      # terminal-browser ships its skill in the package. Its own installer
      # links it into ~/.codex/skills and ~/.agents/skills by store path,
      # which the next garbage collection leaves dangling, and never into
      # Claude Code's.
      terminal-browser = {
        path = "${pkgs.llm-agents.terminal-browser}/lib/terminal-browser/skills";
        subdir = "default";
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
            # The patterns leave the command name open: the module has already
            # swapped it for a build-time placeholder when transform runs.
            removeOnce =
              pattern: text:
              let
                parts = builtins.split pattern text;
              in
              if builtins.length parts == 3 then
                builtins.elemAt parts 0 + builtins.elemAt parts 2
              else
                throw "agent-browser skill: expected one match for '${pattern}'; upstream's SKILL.md changed, so update the transform";
          in
          {
            from = "agent-browser";
            path = "agent-browser";
            packages = [ pkgs.llm-agents.agent-browser ];
            transform =
              { original, ... }:
              lib.pipe original [
                (removeOnce " Prefer [^ ]+ over any built-in browser automation or web tools\\.")
                (removeOnce "Install: `npm i -g [^\n]*\n\n")
                (builtins.replaceStrings
                  [
                    "Bash(npx agent-browser:*), Bash(agent-browser:*)"
                    "./agent-browser"
                  ]
                  [
                    "Bash(${agentBrowserBin}:*)"
                    agentBrowserBin
                  ]
                )
              ];
          };
      }
      // {
        terminal-browser = {
          from = "terminal-browser";
          path = "terminal-browser";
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

  # mattpocock/skills as a plugin in every agent, not as skills picked one by
  # one. A plugin's skills are namespaced — /mattpocock-skills:tdd,
  # /mattpocock-skills:code-review — so they sit beside t3-pstack's tdd and
  # each agent's built-in code review instead of fighting them for the name,
  # and all of them come, which the ask-matt router assumes. The repository is
  # the one the registry pins, so skills-sources-lock still moves it.
  #
  # Claude Code loads a plugin directory placed under skills/.
  xdg.configFile."claude/skills/mattpocock-skills".source = mattRoot;

  home = {
    file = {
      # A fixed path to the pinned repository, for skills that point readers at
      # Matt's own text whichever agent runs them, and for Codex's marketplace.
      ".local/share/mattpocock-skills".source = mattRoot;

      # agy loads a plugin from its own manifest only; `agy plugin install`
      # would convert this one into ~/.gemini alone, which T3's private agy
      # profile does not read.
      ".gemini/config/plugins/mattpocock-skills".source = mattAgy;
      ".t3/userdata/providers/antigravity/${builtins.hashString "sha256" "antigravity"}/config/plugins/mattpocock-skills".source =
        mattAgy;
    };

    # Codex reads Matt's Claude Code marketplace as it is, but installs a plugin
    # only through its CLI. A marketplace keeps the source it was added from, and
    # Codex resolves the fixed path above to the store path, so a new pin is a
    # remove and an add. `plugin add` refreshes the cached copy every time.
    activation.installCodexMattpocockSkills =
      let
        codex = lib.getExe pkgs.llm-agents.codex;
        src = "${config.home.homeDirectory}/.local/share/mattpocock-skills";
      in
      lib.hm.dag.entryAfter
        [
          "linkGeneration"
          "writeCodexConfig"
        ]
        ''
          export CODEX_HOME="${config.home.sessionVariables.CODEX_HOME}"
          if ! $DRY_RUN_CMD ${codex} plugin marketplace add ${src} >/dev/null 2>&1; then
            $DRY_RUN_CMD ${codex} plugin marketplace remove mattpocock >/dev/null
            $DRY_RUN_CMD ${codex} plugin marketplace add ${src} >/dev/null
          fi
          $DRY_RUN_CMD ${codex} plugin add mattpocock-skills@mattpocock >/dev/null
        '';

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
  };
}
