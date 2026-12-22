## Git Staging

- Stage explicit paths only, and commit from the index. `git add -A`/`.`/`-u`
  and `git commit -a` sweep in files left untracked on purpose, and in a public
  repository committing one is publishing it. Claude Code and Codex refuse them;
  don't work around that with `git -C` or a script
- Build the path list from `git status --short`: what you changed plus the
  untracked files you created
- Staging for a build is not staging for a commit. A flake copies only tracked
  files into the store, so a **new** file has to be staged before
  `nix run .#switch` can see it — edits to already-tracked files do not. That
  staging is a build prerequisite, not a commit plan
- Before committing, re-read the index with `git diff --cached --stat` and
  unstage anything the task did not touch: `git restore --staged <path>`
