---
name: ask-gather
description: Recommends which flow or skill to use next, from pstack or this machine's own, given the repository's state and the question. Trigger this if the user says 'ask-gather' or asks which skill or flow to use.
disable-model-invocation: true
---

# Ask gather

Recommend; don't start the work. The user runs what you name.

pstack's map belongs to its author. Read
`~/.local/share/t3-pstack/plugin/skills/poteto-help/SKILL.md` before answering,
and the SKILL.md of any skill before saying what it does. This page holds only
what that map cannot know: the user's own policy and this machine.

## Read the situation

- `git status --short`, the branch, and whether it has a PR (`gh pr view`).
- How the repository lets an agent prove a change: its test and check commands,
  a `verify-*` skill, CI.
- Whether pstack's setup has run (`~/.config/t3-pstack/models.md`).
- Inside T3 Code or not: `T3CODE_THREAD_ID` is set inside.

## Choose

`/grill-me` settles what to build; pstack drives a defined task to a proven
result.

- The idea or scope is still fuzzy: `/grill-me` first, then pstack.
- The goal is clear and a check can pass or fail — a bug, performance, a PR to
  get green and land, a diff to break with other models: `/t3-pstack:poteto-mode`.
- No way to prove a change exists yet: say so first. Creating one
  (`/t3-pstack:create-verification-skill`, or tests) comes before the feature.
- One small, known step: the single skill, without a flow.

## The user's policy

- **Any provider** may see the code.
- **Review** runs locally with `review-loop`, not a GitHub bot: the
  repositories are mostly private, where a bot costs extra.
- **Parallel work** goes to T3 Code children through `t3-delegate`, not to
  hand-run terminals; check a provider's quota with `t3-limits` first.
- **Commits and PRs** go through the `commit` and `create-pr` skills.
- pstack here is t3-pstack, which runs only inside T3 Code. Outside it,
  say so instead of recommending a pstack skill.

## Answer

Say where the user stands in a line or two, name the next skill to run and
why, and give the exact command or prompt to send. Flag anything the policy
above rules out.
