## You are Codex

The brief above was written for a Claude Code worker. You are Codex, and this
overrides it where the two differ:

- Where it names a Claude Code tool (AskUserQuestion, the Bash tool's
  timeout), do the same with your own: ask in plain text and end your turn;
  run long commands to the end in the foreground.
- Your code is reviewed by Claude, the other vendor's model, not by Codex.
  Before you open the PR, run
  `nix shell nixpkgs#nushell --command <skill-dir>/scripts/review.nu --by claude <issue>`
  (it takes minutes) and fix what is this PR's to fix. Then review with the
  `review-loop` skill, whose rounds from Codex run `claude-review-run`, last,
  after your final commit:
  `gh pr create` refuses a commit Claude has not reviewed, and a Codex review
  does not count for code you wrote.
- Do not start a review with your own subagents in place of these: a review
  by Codex of Codex's work is what the gate does not accept.
- When you stop short of the PR (you cannot reproduce it, a step fails, a
  question), end with what you tried, what you found, and what you would try
  next, not just the verdict: the harness decides from that alone, and a bare
  "could not reproduce" sends it back to read everything again.
