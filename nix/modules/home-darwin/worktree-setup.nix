# Prepares a worktree T3 Code has just made, before the agent starts in it:
# T3 Code runs it as the setup script in home-darwin/t3code.nix.
{ pkgs, config, ... }:
let
  worktree-setup = pkgs.writeShellApplication {
    name = "worktree-setup";
    runtimeInputs = [
      config.programs.direnv.package
      pkgs.git
      pkgs.coreutils
      pkgs.diffutils
      pkgs.jq
    ];
    text = ''
      worktree="$1"
      primary="$2"
      [ "$worktree" != "$primary" ] || exit 0

      # foundRC.allowed is 0 for allowed, 1 for not yet allowed, 2 for denied.
      trusted() {
        [ "$(cd "$1" && direnv status --json | jq '.state.foundRC.allowed')" = 0 ]
      }

      # direnv records trust per path and content, so a new worktree's .envrc
      # is blocked even when it is byte for byte the one already allowed in the
      # primary checkout, and every shell opened there starts with an error.
      # Trust is carried over only in exactly that case: direnv judges an
      # .envrc by its content alone, so allowing the same content at another
      # path trusts nothing new. An .envrc the branch has changed still needs
      # `direnv allow` by hand.
      if [ -f "$worktree/.envrc" ] && [ -f "$primary/.envrc" ] \
        && cmp -s "$worktree/.envrc" "$primary/.envrc"; then
        if trusted "$primary"; then
          direnv allow "$worktree" || true
        fi
      fi

      # Files kept out of git live only in the primary checkout, yet an agent
      # needs them from its first turn: CLAUDE.local.md carries the
      # repository's local rules, and .claude/settings.local.json the
      # permission rules that make it ask before pushing. A repository names
      # more in its own untracked files: .worktreelinks, one path per line, to
      # link back to the primary's copy so what an agent writes there outlives
      # the worktree, and .worktreeinclude, gitignore patterns, to copy what
      # each worktree should own (.env, certificates, hook overrides).
      #
      # Either only when git ignores the path in the worktree, whose branch
      # has its own .gitignore: anything else would be staged with the next
      # commit. A rule ending in / matches only a directory, which a copied
      # directory will be but a link never is: git sees a link as a file.
      place() {
        local how="$1" rel="''${2%/}" probe
        [ -e "$primary/$rel" ] || return 0
        # -L as well: a dangling link is still something not to overwrite
        { [ -e "$worktree/$rel" ] || [ -L "$worktree/$rel" ]; } && return 0
        probe="$rel"
        [ "$how" = copy ] && [ -d "$primary/$rel" ] && probe="$rel/"
        git -C "$worktree" check-ignore -q "$probe" || return 0
        mkdir -p "$(dirname "$worktree/$rel")"
        if [ "$how" = copy ]; then
          cp -Rp "$primary/$rel" "$worktree/$rel"
        else
          ln -s "$primary/$rel" "$worktree/$rel"
        fi
      }

      # A worktree missing one of these is still worth having, so a failure
      # skips that path rather than the rest.
      for rel in CLAUDE.local.md .claude/settings.local.json; do
        place link "$rel" || true
      done

      if [ -f "$primary/.worktreelinks" ]; then
        while IFS= read -r rel || [ -n "$rel" ]; do
          case "$rel" in "" | "#"*) continue ;; esac
          place link "$rel" || true
        done <"$primary/.worktreelinks"
      fi

      if [ -f "$primary/.worktreeinclude" ]; then
        git -C "$primary" ls-files -z --others --ignored --directory \
          --exclude-from="$primary/.worktreeinclude" \
          | while IFS= read -r -d "" rel; do
            place copy "$rel" || true
          done
      fi

      # What a worktree needs beyond files, such as its dependencies, the
      # repository prepares in its own tracked, executable .worktree-setup, run
      # in the worktree's direnv environment. Only once direnv trusts that
      # worktree: entering it already runs the branch's flake, so this trusts
      # no code that direnv would not. A failure leaves a worktree worth having.
      if [ -x "$worktree/.worktree-setup" ] && trusted "$worktree"; then
        (cd "$worktree" && direnv exec . ./.worktree-setup) \
          || echo "worktree-setup: .worktree-setup failed in $worktree" >&2
      fi
    '';
  };
in
{
  home.packages = [ worktree-setup ];
}
