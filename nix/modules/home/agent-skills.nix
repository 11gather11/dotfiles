# Agent skills for Claude Code and Codex
# https://github.com/Kyure-A/agent-skills-nix
#
# Skills are deployed to ~/.agents (standard location, which Codex reads) and
# ~/.config/claude/skills. mattpocock/skills and t3-pstack are the exceptions:
# Claude Code loads each whole as a plugin, and Codex does not get them.
{
  pkgs,
  lib,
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

  t3PstackPlugin = "${registrySources."t3-pstack".path}/plugins/pstack";
  # agy reads a plugin's hooks from hooks.json at its root, which the plugin
  # ships in Devin's form; t3-pstack's installer writes this one into each
  # agy copy instead (tools/install/antigravity.mjs).
  t3PstackAgy = pkgs.runCommand "t3-pstack-antigravity" { } ''
    cp -r ${t3PstackPlugin} $out
    chmod -R u+w $out
    cat > $out/hooks.json <<'JSON'
    {
      "t3-pstack": {
        "SessionStart": [
          {
            "type": "command",
            "command": "sh ./hooks/session-start.sh antigravity"
          }
        ]
      }
    }
    JSON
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

  # t3-pstack: poteto's pstack with its Cursor mechanics rewritten for T3
  # Code, so its subagents, panels and PR watches run as T3 child threads on
  # any provider, and reviews can go to another vendor's model. It runs only
  # inside T3 Code. Claude Code loads it as a plugin directory, like the one
  # above, as /t3-pstack:<name>.
  xdg.configFile."claude/skills/t3-pstack".source = t3PstackPlugin;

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
    )
    // {
      # T3 Code starts agy with a profile of its own, named by the SHA-256 of
      # the instance ID, and agy finds plugins only under that profile.
      ".t3/userdata/providers/antigravity/${builtins.hashString "sha256" "antigravity"}/config/plugins/t3-pstack".source =
        t3PstackAgy;
    };
}
