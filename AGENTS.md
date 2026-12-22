# Dotfiles Repository

11gather11's personal dotfiles, managed via **Nix Flake** (nix-darwin + home-manager).

## Core Commands

```bash
nix run .#switch  # Build and apply the configuration (darwin / home-manager)
nix run .#build   # Build the configuration without applying (test/dry-run)
nix run .#update  # Update flake.lock inputs
nix run .#fmt     # Format the tree with treefmt
```

These wrap `nh`. `programs.nh.flake` points it at this repository, so
`nh darwin switch` and `nh darwin build` work from any directory once the
configuration has been applied once.

## Layout Notes

- Every `.nix` under `nix/modules/` is imported automatically by `import-tree`, so
  adding a module is placing the file — and a half-written or scratch file left
  there becomes part of the configuration. Prefix the filename with `_` to have it
  skipped, or keep it outside `nix/modules/`.
- One class of module per directory (`home/`, `home-darwin/`, `home-linux/`,
  `darwin-system/`). A module in the wrong one is applied to the wrong
  configuration: `home.*` and `programs.*` under `home*/`, anything nix-darwin owns
  under `darwin-system/`. `nix/lib/` is not modules.
- `agents/AGENTS.md` is the global instructions for every agent: Claude Code reads
  it as its user CLAUDE.md, and Codex's `AGENTS.md` and agy's `GEMINI.md` are
  generated from it at switch time with its `agents/shared/` imports inlined. Edit
  it and the fragments once; never copy text between agents. Only what one agent
  alone can act on goes apart: `claude/rules/` for Claude Code, `codex/AGENTS.md`
  for Codex, `antigravity/GEMINI.md` for agy.
- Skills reach every agent: `agents/skills/` for the user's own, single skills
  picked from other repositories and the t3-pstack plugin
  (`nix/modules/home/agent-skills.nix`), and
  `.agents/skills/` for this repository's, which Claude Code reads through the
  `.claude/skills` symlink.
- `claude/` is symlinked to `~/.config/claude`, so edits there apply to the running
  Claude Code without a switch.
- Per-directory docs are READMEs (`agents/README.md`), not
  `CLAUDE.md`: they describe the directory rather than instruct an agent, and a
  nested `CLAUDE.md` would load itself into every session that touches the tree.
  `agents/AGENTS.md`, `codex/AGENTS.md` and `antigravity/GEMINI.md` are the global
  instructions under the name their agents read, not directory docs. Read the relevant README before
  editing in its directory.

## Scripting Language Choice

- **Nushell** — the default for any new script. Use the `nushell` skill.
- **Bun Shell or Python** — needs libraries.
- **Bash** — the environment is not ours: Nix build phases, `writeShellApplication`, bootstrap, git hooks.

## Git Workflow

- This is a personal dotfiles repo — **committing and pushing directly to `main` is fine**. Open a pull request only when asked.
- Use **Conventional Commits** for commit messages.

### This repository is public

Everything committed here is published, and that includes commit messages.
Employment is not the subject of this repository, so keep it out of them.

- Do not name employers, clients, internal repositories, organisations or work
  account names in commit messages, comments or file contents. Write "the work
  checkout", "the client organisation", "the work account" instead. Paths are
  fine as `github.com/<org>/<repo>`.
- The same goes for anything describing work: internal service names, ticket
  IDs, customer-facing project names.
- Work configuration deliberately lives outside this repository —
  `~/.gitconfig.work` is untracked and holds the work identity, and the tooling
  here reads it by path. **Do not make any of it declarative.** In a public
  repository, declaring a value and publishing it are the same act.
- Personal identity is already public and needs no such care.

Rewriting published history only half works, so keep these names out from the
first draft. Explanations lose nothing by being generic: the reasoning survives
with "the client" in place of its name.

## Applying Changes

Editing a Nix file does not change the system until you switch. The pre-commit
hook runs treefmt and the Nix linters; the post-commit hook runs `nix run .#switch`
when a path listed in `nix/lib/applied-paths.nix` changed (`flake.nix`,
`flake.lock`, `nix/`, `agents/`, `codex/AGENTS.md`, `antigravity/GEMINI.md`,
`registry/`, `karabiner/`). CI's Nix build uses the same list. Run
`nix run .#switch` by hand when you need the change active before committing.

The switch needs `sudo`, which waits for Touch ID, so the hook skips it for commits
an agent makes. Commit and push, then tell the user that `nix run .#switch` is
still to be run.
