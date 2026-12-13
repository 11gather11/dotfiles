---
name: review-loop
description: Reviews a change with the other vendor's model in a loop until it approves, and records the review for the PR gate. Use when the user asks for a review or code review, or before opening a pull request.
---

# Review Loop

Adapted from [t3dotgg/tstack](https://github.com/t3dotgg/tstack) `sol-loop`
(MIT, see `LICENSE`).

A review in the session that wrote the change catches little, and a model
shares its own blind spots, so send it to the other vendor's model and loop
until it approves. Make the most minimal changes that answer the reviewer.
Watch for scope creep and push back when a finding is wrong.

## Reviewer

Each round is one command, run from the worktree whose commit is reviewed:

| Author          | Reviewer            | When it cannot be reached |
| --------------- | ------------------- | ------------------------- |
| Claude Code     | `codex-review-run`  | `gemini-review-run`       |
| Codex           | `claude-review-run` | `gemini-review-run`       |
| agy (Gemini)    | `codex-review-run`  | `claude-review-run`       |
| any other agent | `codex-review-run`  | `claude-review-run`       |

Never review with your own vendor's model: the PR gate counts only a review
by another vendor than the author's.

All send the same brief: review only, findings graded blocker / should / nit,
and a `VERDICT:` line. It lives in
`nix/modules/home/programs/claude-code/review-gate.sh`, so a delegated
child that calls the command gets the same one, and so does the default model.
Pass `--model` only when the user names one.

A run takes minutes: run it in the background and read the result when it
ends. Timeout, error or no reply is not approval. If the reviewer cannot be
reached, run the one the table names for that case and say so; if neither
can, report the blocker. Never review it yourself. Do not edit the scoped files while it runs.

## Budget

- Default: 3 rounds. Round 1 is full; later rounds check only changed code and
  open findings.
- Extend to 5 only for security, permissions, auth, data loss, or
  state/concurrency while a blocker or should stays open with evidence, or when
  the user asks.
- Stop early if a round returns only nits. Declined nits and comment, doc, or
  format-only fixes need no new round.
- One reviewer only.
- Keep a ledger: id, severity, outcome. Never guess it.

## 1. Scope

Run `git status --short`. Do not stash, discard, or include unrelated changes.
Pick the flag; ask when it is unclear:

- A branch or PR: `--base <branch>`, the equivalent of `git diff <branch>...HEAD`.
  For a PR, `gh pr view <n> --json baseRefName,headRefOid`, and confirm `HEAD`
  is the PR head, or ahead only by this change.
- A commit: `--commit <sha>`.
- Uncommitted changes: `--uncommitted`. This covers no commit, so it never
  opens the PR gate; commit and review with `--base` before opening one.

State the intent and what is out of scope in 1-2 sentences, and run the
covering checks: do not send code this change breaks.

## 2. Round 1

With your reviewer from the table; Claude Code's is shown here and below.

```bash
codex-review-run --base main --intent "<intent>. Out of scope: <scope>. Checks: <results>"
```

## 3. Answer findings

Check each finding and its severity yourself. Another path, a rare case, or a
small cost is a nit, whatever label it came with.

- Agree: the smallest fix. Prefer deleting or narrowing over a new lock, cache,
  helper, or option. Add one focused test that fails without the fix, if the
  intent needs it.
- Disagree: say why, with evidence (file:line, test, output).
- Out of scope or nit: decline in one line and list it as a follow-up.

Update the ledger, re-run the checks and `git diff --shortstat <base>`. If the
review grew the diff, cut first. When a second round finds new problems in the
same addition, stop hardening it: take that addition out of this change and
list it as a follow-up. Do not agree just to end the loop. Commit the
fixes: the PR gate records the commit a round covered, so the round that
approves has to be the one over the commit the PR comes from.

## 4. Next round

Start one only if budget remains and a blocker or should is open, behaviour
code changed, or the approval does not cover the current diff. Write the ledger
to a file, one line per id (`S1 fixed: <how>`, `S2 disagree: <evidence>`,
`S3 declined: <why>`), and pass it with the same scope and intent:

```bash
codex-review-run --base main --intent "<intent>" --ledger <ledger file>
```

The reviewer then looks only at open ids and changed code, marking each old id
resolved or still open.

## 5. Stop

- Agreed: APPROVE on the current commit, no blocker or should open, and no
  concern of your own.
- Stuck: an item stays disputed after two replies, or the budget ends. Show
  both sides in 2-3 lines each; the user decides. Budget end is not approval.

Do not push during the loop. Push afterwards only if the user asked to push,
ship, or update the PR. Leave the review out of the PR, its commits and its
comments: name no model or review run there. The gate's local record is the
trace.

Report: rounds, model, what the review changed, diff size before and after,
fixed and declined findings with reasons, and whether you pushed.
