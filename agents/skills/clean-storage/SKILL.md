---
name: clean-storage
description: Frees disk space by clearing package and build caches, removing merged git worktrees, and checking Nix garbage collection. Use when the user asks to free up storage or disk space, or to clean caches or worktrees.
context: fork
---

# Clean Storage

Adapted from [ryoppippi/dotfiles](https://github.com/ryoppippi/dotfiles)
`clean-storage` (MIT, see `LICENSE`).

Note `df -h /` before and after. Run everything below without asking,
skipping a tool or directory that is not there, and report the space freed
and anything that failed or was kept.

## Caches

- `uv cache clean`
- `bun pm cache rm`
- `npm cache clean --force`
- `pnpm store prune --store-dir <dir>` for each of `~/.local/share/pnpm/store`
  and `~/Library/pnpm/store` that exists, then delete `~/Library/Caches/pnpm`
- `brew cleanup --prune=all -s`
- `xcrun simctl delete unavailable`
- Delete each `code_sign_clone.*` under
  `$(getconf DARWIN_USER_TEMP_DIR)/../X/com.google.Chrome.code_sign_clone`
  that no running process (`ps -axo command=`) starts from. Chrome leaves one
  behind whenever it is killed instead of quit.
- Delete: `~/.cargo/registry/cache`, `~/.cargo/registry/src`,
  `~/.cargo/git/checkouts`, `~/Library/Caches/go-build`,
  `~/Library/Developer/Xcode/DerivedData`,
  `~/Library/Developer/Xcode/iOS DeviceSupport`,
  `~/Library/Developer/CoreSimulator/Caches`,
  `~/Library/Caches/com.apple.dt.Xcode`, `~/Library/Caches/ms-playwright`

## Worktrees

For each main checkout in `ghq list -p` that has linked worktrees (its
`git rev-parse --git-dir` equals its `--git-common-dir`), run
`wt -C <checkout> step prune --dry-run`, then the same without `--dry-run`.
It removes only worktrees and branches already integrated into the default
branch, and skips any younger than a day, so a worker still running keeps its
worktree. Report what it skipped and why.

T3 Code's storage cleanup owns `~/.t3/worktrees`; its policy is
`storageCleanup` in `nix/modules/home-darwin/t3code.nix` of the dotfiles
repository. Leave that directory alone, and if `dust` shows it dominating,
report its size and the policy.

## Nix

Garbage collection needs root, so it is left to the weekly `nh-clean` launch
daemon (`nix/modules/darwin-system/nh-clean.nix`). Read the end of
`/var/log/nh-clean.log` and its date. If it is older than eight days or ends in
an error, report that and suggest
`! sudo nh clean all --keep-since 30d`, unless `pgrep -f 'nh clean'` shows one
already running.

## Boundaries

- Never delete anything else without asking: `~/.cache/.bun` (Bun's install,
  not its cache), simulator devices, Xcode archives, or browser profiles.
- To free more, measure with `dust` and ask first.
