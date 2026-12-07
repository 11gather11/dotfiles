## Nix

- Add `--print-build-logs --show-trace` only when debugging a failing build or evaluation; leave them off otherwise.
- In CI, prefer `nix profile add --inputs-from . nixpkgs#<tool>` (or `.#<package>`) over `nix develop` — a full dev shell is slow to set up.
- Keep a simple flake dependency-free: plain `outputs` needs no framework. Once per-system boilerplate becomes unwieldy, reach for `flake-parts` modules — never `flake-utils`.

## Missing Commands

- Never install a tool globally (`npm i -g`, `pnpm add -g`, `uv tool install`, `brew install` and the like): this machine is declared in Nix, and a global install is invisible to that declaration.
- Run a missing command through the project first, `direnv exec . <command>`, then comma, `, <command>` (`, -p <command>` lists the candidates when it picks the wrong package), then `nix run nixpkgs#<package> -- <args>`. A script whose interpreter is missing runs as `nix shell nixpkgs#<package> --command ./<script>`.
- Prefix a Nix or comma command that fetches from GitHub with `gh-nix`: it passes `gh`'s token without putting it in the command or the environment, and a rate-limit error means it was left off.
