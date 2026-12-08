---
name: ask-gather
description: Recommends which flow or skill to use next, from Matt Pocock's skills, pstack, or this machine's own, given the repository's state and the question. Trigger this if the user says 'ask-gather' or asks which skill or flow to use.
disable-model-invocation: true
---

# Ask gather

Recommend; don't start the work. The user runs what you name.

The maps belong to their authors. Read both before answering, and the SKILL.md
of any skill before saying what it does:

- `~/.config/claude/skills/mattpocock-skills/skills/engineering/ask-matt/SKILL.md`
- `~/.config/claude/skills/pstack/skills/poteto-help/SKILL.md`

This page holds only what those maps cannot know: the user's own policy and
this machine.

## Read the situation

- Work or personal: a checkout under `~/ghq-work/` is work.
- `git status --short`, the branch, and whether it has a PR (`gh pr view`).
- How the repository lets an agent prove a change: its test and check commands,
  a `verify-*` skill, CI.
- Whether Matt's setup has run (`docs/agents/`, an `## Agent skills` section in
  CLAUDE.md or AGENTS.md, `GLOSSARY.md`) and whether pstack's has
  (`~/.config/claude/rules/pstack-models.md`).
- Inside T3 Code or not: `T3CODE_THREAD_ID` is set inside.

## Choose

Matt's skills shape what to build; pstack drives a defined task to a proven
result. The user's leaning, from building on both, is:

- The idea or scope is still fuzzy, or the work spans sessions: Matt's main
  flow, from `/mattpocock-skills:grill-with-docs`.
- The goal is clear and a check can pass or fail — a bug, performance, a PR to
  get green and land, a diff to break with other models: `/pstack:poteto-mode`.
- No way to prove a change exists yet: say so first. Creating one
  (`/pstack:create-verification-skill`, or tests through
  `/mattpocock-skills:tdd`) comes before the feature.
- One small, known step: the single skill, without a flow.

Both maps run their own TDD and review. Name the one that belongs to the flow
you chose rather than mixing them.

## The user's policy

- **Any provider** may see work and personal code alike.
- **Review** runs locally with `review-loop`, for both: work repositories
  cannot take a GitHub bot, and personal ones are mostly private, where a bot
  costs extra. Work still runs in herdr-app until it moves to T3 Code.
- **Parallel work** goes to T3 Code children through `t3-delegate`, not to
  hand-run terminals; check a provider's quota with `t3-limits` first.
- **Commits and PRs** go through the `commit` and `create-pr` skills.
- pstack is written for Cursor: steps needing a Cursor-only feature are
  skipped, per its Claude Code adapter.

## Answer

Say where the user stands in a line or two, name the next skill to run and
why, and give the exact command or prompt to send. Flag anything the policy
above rules out.
