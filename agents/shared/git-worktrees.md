## Git Worktrees

- Before creating or switching a worktree, compare
  `git rev-parse --path-format=absolute --git-dir` with
  `git rev-parse --path-format=absolute --git-common-dir`
- If the paths differ, the current directory is already a linked worktree; stay
  there and do not switch unless the user explicitly requests a worktree
  lifecycle operation
