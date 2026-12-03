---
name: ask-codex
description: Gets an independent opinion from Codex, or hands it a task. Use when the user asks to ask Codex, or before a significant approach is settled.
---

<!--
Example prompts:
  /ask-codex Review my implementation plan
  /ask-codex Is this the right approach for error handling?
-->

# Ask Codex

This skill is shared by Codex Desktop, Codex CLI, and other agents. Choose the
execution path that matches the current agent:

- **Inside T3 Code** (`T3CODE_THREAD_ID` set): use the `t3-delegate` skill, so
  Codex runs as a child thread the user can watch.
- **Inside Codex (Desktop or CLI):** delegate to a native subagent. Never run
  `codex exec` from here; that starts a nested Codex process.
- **Outside Codex:** use the Codex CLI path below for an independent agent.

Both paths take a self-contained prompt: the subagent sees none of this
conversation, so whatever it cannot infer has to be in the prompt.

## Native subagent path

Use one native subagent for either job. Ask it to return the requested facts with
citations (`URL` or `file:line`), and ask for verbatim quotes where exact spelling
matters.

For a second opinion, ask for an independent assessment, then compare it with
your own reading and preserve disagreements in the response. For delegated grunt
work, ask for the small conclusion rather than forwarding the whole transcript.

Leave the model and effort alone. `nix/modules/home/programs/codex.nix` sets both
for native subagents and explains the choice in a comment beside each value.

## Codex CLI path

Use this path only outside Codex:

```sh
codex exec "<question>"
```

Leave the model alone — the reasoning effort in Codex's own config is what makes
the answer worth having. Treat the reply as one data point: compare it against your
own reading of the codebase, report both views to the user with the disagreements
intact, and prefer established project patterns where they conflict.
