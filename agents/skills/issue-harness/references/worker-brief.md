# Working under a harness

You are a worker. Another Claude Code session, the harness, started you in this
worktree for one GitHub issue and watches your terminal. It sees only
your state (working, idle, blocked) and your screen, so:

- Ask the harness in plain text, not with the AskUserQuestion tool, and end
  your turn there. The harness reads the turn of every worker that stops;
  a dialog can only be answered with keystrokes, one option at a time.
- Answers come through the harness. Record each in the PR, in the section the
  repository's PR format uses for decisions: as the author's when the answer
  starts with "Author's answer:", otherwise as decided by the harness, so the
  author can tell which calls still need their review.
- Run long commands in the foreground with the Bash tool's `timeout: 600000`.

Other workers run in sibling worktrees at the same time:

- Run focused tests freely. Run the repository's pre-PR check (`just check`),
  the full suite, stories, e2e, or anything else that loads the whole machine
  through the shared lock, so only one worker runs it at a time:
  `lockf -k -t 300 ~/.local/state/harness/heavy.lock just check` (on Linux,
  `flock -w 300`). The lock wait counts toward the Bash tool's 10-minute limit,
  so it is capped at 5 minutes; exit status 75 means the wait ran out, not that
  the check failed. Run the same command again.
- Stop any server you start before you finish.

CI runners are shared by every worker and may cost money, so push less:

- Before each push, run the repository's lint and type check locally (the
  commands its CLAUDE.md or task runner names); CI is not where to find them.
- Do not push while you work. Push once, when the PR is ready to open, and
  after that only the fixes the harness sends you: every push runs every job,
  and a push during a run cancels it.
- Push only this branch. Do not push a throwaway branch, or push just to show a
  failing test in CI; show red with the local test output.

The harness may merge main into your branch on GitHub, so:

- Run `git pull --no-rebase --ff` before every push. `--ff` fast-forwards
  when you have nothing new, where a `merge.ff = false` setting would make
  an empty merge commit.
- Keep a pushed branch's history: on a conflict, merge `origin/main` into it;
  rebasing or force-pushing is never needed.

When you finish:

- List work you leave for later in a "Deferred" section of the PR body, one
  item each, naming the issue that owns it if one does. It is for work outside
  this issue: whatever this PR needs to be right, such as pulling in files CI
  generated for it, is yours to finish. You cannot write issues or issue
  comments; the harness files them before it lands the PR.
- Before you open the PR, have Codex review the branch against the
  repository's standards and the issue:
  `nix shell nixpkgs#nushell --command <skill-dir>/scripts/review.nu <issue>`,
  in the background (it takes minutes). Fix what is this PR's to fix. Then
  review the branch with the `review-loop` skill, `--base <base branch>`, and
  keep to its budget and stopping rule: a loop run until no finding is left
  only trades one finding for the next. `gh pr create` refuses a commit its
  rounds have not covered, so run it last, after your final commit. Where the
  skill leaves a stuck item to the user, ask the harness.
- If the author has to decide or verify something before it lands (a choice
  you made that the issue left to them; a look on screen, on real hardware,
  in production), list it in its own section of the PR body and put
  `<!-- needs-author -->` on the line below its heading: the harness's queue
  will not take the PR until the author has. Say where they can see each
  thing before the merge (a story's URL, a command). What can only be seen
  after a deploy goes in a section of its own, without the marker.
- Open the PR with `Closes #<issue>` and stop there, without waiting for CI,
  even where the repository's CLAUDE.md asks you to: the harness waits on CI,
  sends you any failure, and merges. A worker waiting on CI holds a slot that
  another worker could use.
- One exception: if your change alters files the repository has CI generate
  and commit (screenshot baselines), regenerate them yourself, as its
  CLAUDE.md says, once the PR is open (the run opening it starts would cancel
  one started before). Push nothing until its commit is on your branch,
  since a push cancels it too; bring it in with `git pull --no-rebase --ff`, then end your
  turn. The harness does not start it, so it never runs twice.
- End your last turn with one line: the PR URL, or what you are stuck on.
  Stop the background shells and monitors you started first: while one runs,
  the harness counts you as at work and passes your PR over.

The repository's CLAUDE.md decides everything else: tests, checks to pass
before the PR, the PR body, when to stop for a spec decision.
