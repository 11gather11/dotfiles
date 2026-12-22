---
name: create-pr
description: Branches, commits, pushes, and opens a pull request or a stack of PRs. Use before opening any PR, whether the user asks for one or the task calls for it.
---

# Create PR

A PR is one reviewable responsibility and may hold several commits. Split
independent work into separate PRs; stack only work that depends on another PR.

## Workflow

1. Read `git status --short`, `git branch --show-current`, and `git diff --stat`,
   and check whether a PR for this branch already exists (`gh pr view`).
   Work on the user’s named branch, creating or switching to it as needed.
   Otherwise create a `feature/`, `fix/`, or `chore/` branch when on `main`.
2. Leave out unrelated changes, temporary files, secrets, and debug edits, then
   commit with the `commit` skill.
3. Title: follow the repository's convention (check recent merged PRs; default
   to a Conventional Commit type). State why the change matters, not the
   mechanism:
   - ❌ `perf(server): negotiate permessage-deflate on the websocket`
   - ✅ `perf(server): cut websocket frame size by 70%+ with gzipping`
4. Body: the repository's PR template where it has one, otherwise
   the problem and its cause, why this fix and what was rejected, the evidence
   that it works, and what a merge could break. Pass it with `--body-file -`,
   and attach real screenshots or videos with `gh pr create --attach`.
5. Publish:
   - Ordinary PR: `git push -u origin <branch>` and `gh pr create --base <target-branch>`
     using the requested target, or the repository default when unspecified.
     If GraphQL is rate limited, use
     `gh api repos/<owner>/<repo>/pulls -f title=... -f head=... -f base=... -F body=@<file>`.
   - Stacked PRs (when asked, or the branch is already stacked): use the
     `gh stack` extension (`gh stack --help`), verifying parent-child ancestry, and report every PR URL
     from bottom to top.
6. Report the PR URL. Don't call it ready until checks and review feedback have
   been looked at.
