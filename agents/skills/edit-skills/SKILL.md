---
name: edit-skills
description: Conventions for agent instructions and skills in the 11gather11/dotfiles repository. Use when the user asks to add, edit, or audit a skill, a rule, CLAUDE.md, or an agents/shared fragment there.
---

# Agent Instructions

Global instructions (`agents/AGENTS.md`, `claude/rules/*.md`, `agents/shared/*.md`,
`codex/AGENTS.md`, `antigravity/GEMINI.md`) and every skill's name and description load into every
session; skill bodies load only when chosen. Every line has to earn that cost.

This skill owns where things go and which rules they follow. How to word them
— pointers, completion criteria, leading words, pruning — is
`mattpocock-skills:writing-for-agents`; read it for the prose itself.

## Rules Here

- Prefer tooling to prose. A rule a lint, hook, formatter, or script can enforce
  belongs there; delete the sentence.
- One home per fact. Link another skill by name instead of copying it, and never
  restate the global instructions in a skill.
- The `name` is the word the user would use (`commit`, `merge-main`, not
  `helper`).
- The `description` says what the skill does, then when to use it in the words
  the user types. For an action agents also take unasked (commit, open a PR),
  name the action itself: "Use before any commit, whether the user asks to
  commit or the task calls for one."
- Add a skill only for repeated work that needs specialised steps or local
  facts; otherwise extend an existing one. Delete one that no longer earns its
  trigger.

## In the Dotfiles Repository

- Local skills in `agents/skills/<name>/` are enabled automatically by
  `nix/modules/home/agent-skills.nix` and deployed to `~/.agents/skills/` and
  `~/.config/claude/skills/`. For packages or a transform, add them under
  `skills.explicit.<name>`, as `agent-browser` does.
- Renaming a skill means updating every reference:
  `rg -n '<old-name>' --hidden -g '!.git'`, including other skills,
  `agents/shared/`, and the `.agents/skills/` pages and records.
- A new `agents/shared/` fragment needs only an `@` import in `agents/AGENTS.md`:
  Codex's AGENTS.md and agy's GEMINI.md are built from those imports. A rule
  only Claude Code can act on goes in `claude/rules/`, one only Codex can in
  `codex/AGENTS.md`, and one only agy can in `antigravity/GEMINI.md`.
- For a pointer to a repo file as the source of truth, `review-loop` is the
  model: it says the model choice "is made and explained in
  `nix/modules/home/programs/codex.nix`" rather than restating it.
- Deploy by staging the changed paths, then `nix run .#switch`.

### External Skills

External skill repositories are pinned in `registry/sources/`, not as flake
inputs.

1. Add a pin manifest, e.g. `registry/sources/my-skill.nix`:
   ```nix
   {
     pin = {
       type = "github";
       owner = "owner";
       repo = "repo";
       branch = "main";
     };

     subdir = "path/to/skills";
     idPrefix = "my-skill";
     filter.maxDepth = 1;
   }
   ```
2. Stage the new manifest by its exact path so Nix can see it, then resolve it
   with `nix run .#skills-sources-lock`. A manifest without a
   regenerated lock fails evaluation, so always run the two together; updating
   pins is the same pair.
3. Select the skill in `agent-skills.nix`: `skills.explicit.<id>` when it needs
   `packages` or a `transform`, otherwise its prefixed catalogue ID in
   `skills.enable`.
4. Review and stage only the changed manifest, `registry/sources.lock.json`,
   and `nix/modules/home/agent-skills.nix`, then run `nix run .#switch`.

## Auditing the Collection

1. From the repository root, run `agents/skills/edit-skills/scripts/audit.nu`
   and `agents/skills/edit-skills/scripts/audit.nu .agents/skills` for SKILL.md
   lengths and frontmatter limits. Both directories hold skills.
2. Read every name and description together —
   `rg -N '^(name|description):' agents/skills/*/SKILL.md .agents/skills/*/SKILL.md` — and look for
   overlapping triggers (merge, or cross-link by name), descriptions that
   lack what the skill does or the words the user types, and names
   that are not the word the user would use.
3. Read each body for stale paths and commands, copied docs, duplicated global
   rules, and micro-rules that tooling could enforce.
4. Report one line per finding (skill, issue, fix), then fix.

If an agent reports that skill descriptions were trimmed to fit its context
budget, shorten descriptions first, then disable unused skills.
