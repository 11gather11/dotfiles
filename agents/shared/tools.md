# Preferred Tools

Use these tools instead of their standard alternatives:

| Tool             | Replaces | Description         |
| ---------------- | -------- | ------------------- |
| `rg`             | grep     | Fast search         |
| `fd`             | find     | File finder         |
| `bat`            | cat      | Syntax highlighting |
| `eza`            | ls       | Git-aware listing   |
| `dust`           | du       | Disk usage          |
| `typos`          | -        | Spell checker       |
| `bunx` / `bun x` | npx      | Package runner      |
| `uv run`         | python   | Python runner       |
| `jq`             | -        | JSON processor      |
| `gh`             | -        | GitHub operations   |

For code pattern searches (constructs, structure, not plain text), use `ast-grep` (see `ast-grep --help`) rather than `rg`.

## Shell

`zsh` is the login shell; `home.sessionVariables` (published to launchd on macOS) and `~/.zshenv` provide the Nix PATH and non-interactive direnv for both humans and agents.

- Run commands directly. Use `zsh -lc '<command>'` only when a runner starts without login-shell PATH.
- Commands already start in the working directory, so don't add a redundant `cd <path> &&`. For another directory, use the harness's working-directory parameter where it has one, or the command's own option (`git -C`, `nix --flake`, `pnpm -C`); tools that read config or direnv from the working directory need one of these, not just absolute paths.
- For complex multi-line commands, prefer an existing script, or create one with the right shebang and invoke it with the appropriate interpreter.

## Reading Other Repositories

- A handful of known files: `gh repo read-file` / `gh repo read-dir` instead of cloning.
- A whole repo (searching, history, running builds): clone with `ghq` instead of `git clone` into `/tmp` or the current project. Refresh an existing clone with `git fetch` and read the fetched ref, keeping any local work intact. Treat the clone as read-only reference; never commit or push to it.

## Tips

- if you use `gh do` command, you can pass github credentials via environment variables. See `gh do --help` for more details.
