## Git Worktrees

- Before creating or switching a worktree, compare
  `git rev-parse --path-format=absolute --git-dir` with
  `git rev-parse --path-format=absolute --git-common-dir`
- If the paths differ, the current directory is already a linked worktree; stay
  there and do not switch unless the user explicitly requests a worktree
  lifecycle operation
- In T3 Code, move the thread into a new worktree with `t3_worktree_handoff`:
  `git worktree add` and `EnterWorktree` move only the shell, and the thread
  stays on the old checkout. A handoff below Full access skips the project's
  setup scripts, so in the new worktree run
  `worktree-setup "$PWD" "<main checkout>"`, then read its `CLAUDE.local.md`,
  which did not exist when the session loaded its instructions
