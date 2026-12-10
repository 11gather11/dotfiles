---
name: t3-delegate
description: Delegates work to another provider or model as a T3 Code child task. Use inside T3 Code when the user asks to delegate, or instead of shelling out to `codex` or `claude -p`.
---

# Delegate inside T3 Code

Adapted from [ryoppippi/dotfiles](https://github.com/ryoppippi/dotfiles) `t3-delegate`
(MIT, see `LICENSE`).

T3 Code injects the `t3-code` MCP server into its threads, and
`t3-code:delegate_task` runs another provider as a child thread the user can
watch, from the desktop app or the phone. The tool descriptions are
authoritative; this covers what they leave implicit. Tools may be deferred:
try the named tool before calling it absent. A thread is inside T3 Code when
`T3CODE_THREAD_ID` is set. If delegation is unavailable, report that rather
than switching to a CLI or another provider without the user asking.

1. Call `t3-code:orchestrator_capabilities` and take the provider and model
   from its live catalogue. Always pass `target.model`: without it a provider
   falls back to its first advertised model, not its newest. For Codex, use
   the model `nix/modules/home/programs/codex.nix` chooses, if the catalogue
   has it. Leave `target.options` (effort and the like) out unless the user
   named one: a child on this thread's provider and model inherits its
   options, and one on another model starts at that model's defaults.
   Raising effort spends more of the subscription than the work usually
   needs.
   Before choosing a provider, check its remaining quota with
   `t3-limits` (the command), and route away from one near its limit.
2. Write a self-contained `task`: the child sees none of this conversation, so
   name the files, the decision at stake, the constraints, and the answer
   shape.
3. Call `t3-code:delegate_task`:
   - `interactionMode: "plan"` for anything read-only, and say "do not edit
     files" in the task too.
   - Check the inherited interaction and runtime modes in capabilities: edit
     work needs an edit-capable parent. The child inherits this thread's
     runtime mode and can never run broader.
     Do not escalate permissions to avoid an approval prompt. Only the user
     can answer the child's permission prompts; they appear in this thread
     under the child's name, so tell the user when one is likely.
   - Leave `isolation` unset (the shared checkout) unless the child edits
     files while other work continues here and needs nothing uncommitted.
     Each worktree starts from the last commit, duplicates build outputs, and
     stays on disk long after the child finishes, so read-only children
     (review, research, verification) never get one.
   - A child's worktree gets the project's setup scripts only when this
     thread runs in Full access, so below it the `.envrc` stays blocked and
     the files git ignores (`CLAUDE.local.md`, `.claude/settings.local.json`,
     `.env`) are missing. Start the task with: run
     `worktree-setup "$PWD" "<main checkout>"`, giving this checkout's main worktree
     (`git rev-parse --path-format=absolute --git-common-dir`, minus `/.git`).
   - Children that edit run side by side on this machine and share its CI.
     Tell each to run whole-machine checks (the full suite, stories, e2e, the
     pre-PR check) under one lock so only one runs at a time —
     `lockf -k -t 300 ~/.local/state/heavy.lock <command>`, where exit 75
     means the wait ran out and it should run again — and to push once, when
     its PR is ready: every push runs every job.
   - `mode: "wait"` when the answer gates your next step; otherwise
     `"async"`, and let the completion wake you instead of polling.
   - A fresh, stable `clientRequestId` per round, so retries don't duplicate.
4. For another round, call `delegate_task` again with the original brief, the
   earlier findings, and your responses — not `t3_thread_send`.
5. Use the child thread link returned by T3 verbatim.

For `hasPendingQuestion`, use `t3-code:t3_pending_request` to read the
question and respond with `action: "respond"`, its `requestId`, the child's
`threadId`, and `answers`, or let the user answer. It cannot approve
permissions. A `waitTimedOut` child is still running: retain its task ID and
follow the response's `next` instruction; do not poll or start a duplicate.
