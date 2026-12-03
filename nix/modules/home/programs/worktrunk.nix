# Git worktree manager. The agents here are told to create worktrees with `wt`
# rather than raw `git worktree` — see agents/shared/git-worktrees.md.
#
# docs
# https://worktrunk.dev/hook/
{
  pkgs,
  lib,
  config,
  ...
}:
let
  tomlFormat = pkgs.formats.toml { };

  # herdr-app shows a worktree as a space nested under its repository's, but
  # only once a space exists for it, and wt never tells it. The hooks below
  # call this in a herdr-app terminal (herdr-core sets HC_TERMINAL_ID) to open
  # a space when a worktree is created and close it when it is removed.
  #
  # herdr-app is not on runtimeInputs: the app installs its own CLI into
  # ~/.local/bin, which is on PATH, and no package here provides it.
  wt-herdr = pkgs.writeShellApplication {
    name = "wt-herdr";
    runtimeInputs = [ pkgs.jq ];
    text = ''
      [ -n "''${HC_TERMINAL_ID:-}" ] || exit 0
      command -v herdr-app >/dev/null || exit 0
      case "$1" in
        open)
          # issue-harness opens a worker's space itself, with Claude as its
          # only terminal; a space opened here would add a shell beside it.
          if [ -n "''${HARNESS_WORKER:-}" ]; then
            exit 0
          fi
          path="$2"
          branch="$3"
          # space.new selects the space it makes; the worktree should appear
          # without taking the screen from whoever ran `wt`, so the space shown
          # before is selected again.
          shown="$(herdr-app ls | jq -r 'first(.spaces[] | select(.active) | .id) // empty')"
          herdr-app "do" space.new --folder "$path" --name "$branch" >/dev/null
          if [ -n "$shown" ]; then
            herdr-app "do" space.select --id "$shown" >/dev/null
          fi
          ;;
        close)
          path="$2"
          # A space's folder is where its first terminal is now, which may be
          # below the checkout's root.
          herdr-app ls \
            | jq -r --arg p "$path" '.spaces[] | select(.folder == $p or (.folder | startswith($p + "/"))) | .id' \
            | while read -r id; do herdr-app "do" space.close --id "$id" --confirmed true >/dev/null; done
          ;;
      esac
    '';
  };
  wtHerdr = lib.getExe wt-herdr;

  # direnv records trust per path and content, so a new worktree's .envrc is
  # blocked even when it is byte for byte the one already allowed in the
  # primary checkout, and every shell opened there starts with an error. Trust
  # is carried over only in exactly that case: direnv judges an .envrc by its
  # content alone, so allowing the same content at another path trusts nothing
  # new. An .envrc the branch has changed still needs `direnv allow` by hand.
  wt-direnv = pkgs.writeShellApplication {
    name = "wt-direnv";
    runtimeInputs = [
      config.programs.direnv.package
      pkgs.jq
      pkgs.diffutils
    ];
    text = ''
      worktree="$1"
      primary="$2"

      [ -f "$worktree/.envrc" ] && [ -f "$primary/.envrc" ] || exit 0
      cmp -s "$worktree/.envrc" "$primary/.envrc" || exit 0

      # foundRC.allowed is 0 for allowed, 1 for not yet allowed, 2 for denied.
      allowed="$(cd "$primary" && direnv status --json | jq '.state.foundRC.allowed')" || exit 0
      [ "$allowed" = 0 ] || exit 0

      # This runs as a pre- hook, where a failure would abort creating the
      # worktree; a worktree whose .envrc stays blocked is still worth having.
      direnv allow "$worktree" || true
    '';
  };

  # Files kept out of git live only in the primary checkout, yet an agent
  # started in a new worktree needs them from its first turn: CLAUDE.local.md
  # carries the repository's local rules, and .claude/settings.local.json the
  # permission rules that make it ask before pushing. Each is linked back to
  # the primary's copy, and only when git ignores that path in the worktree:
  # a link at a path git does not ignore would be staged with the next commit.
  #
  # A repository names more such paths, one per line, in its own untracked
  # .worktreelinks: what those rules point the agent at, kept where it is so
  # that what an agent writes there outlives the worktree. Files each worktree
  # should own instead (.env, certificates, hook overrides) are copied from
  # the repository's .worktreeinclude, which `wt step copy-ignored` reads.
  wt-local-files = pkgs.writeShellApplication {
    name = "wt-local-files";
    runtimeInputs = [
      pkgs.git
      pkgs.coreutils
      pkgs.worktrunk
      pkgs.jq
    ];
    text = ''
      worktree="$1"
      primary="$2"
      [ "$worktree" != "$primary" ] || exit 0

      # Whether git ignores the path in the worktree, whose branch has its own
      # .gitignore. A rule ending in / matches only a directory, which a copied
      # directory will be but a link never is: git sees a link as a file.
      ignored() {
        local rel="$1"
        [ "''${2:-}" = copy ] && [ -d "$primary/$rel" ] && rel="$rel/"
        git -C "$worktree" check-ignore -q "$rel"
      }

      link() {
        local rel="$1"
        [ -e "$primary/$rel" ] || return 0
        # -L as well: a dangling link is still something not to overwrite
        [ -e "$worktree/$rel" ] || [ -L "$worktree/$rel" ] && return 0
        ignored "$rel" || return 0
        mkdir -p "$(dirname "$worktree/$rel")"
        ln -s "$primary/$rel" "$worktree/$rel"
      }

      # This runs as a pre- hook, where a failure would abort creating the
      # worktree; a worktree without these files is still worth having.
      for rel in CLAUDE.local.md .claude/settings.local.json; do
        link "$rel" || true
      done

      if [ -f "$primary/.worktreelinks" ]; then
        while IFS= read -r rel || [ -n "$rel" ]; do
          rel="''${rel%/}"
          case "$rel" in "" | "#"*) continue ;; esac
          link "$rel" || true
        done < "$primary/.worktreelinks"
      fi

      # Only what the worktree's branch ignores too: the primary's branch may
      # ignore keys and certificates that this branch would stage. So the plan
      # comes from `wt step copy-ignored` and the copying is done here.
      plan="$(wt -C "$worktree" step copy-ignored --require-include --dry-run --format json 2>/dev/null)" || plan=""
      if [ -n "$plan" ]; then
        jq -r '.entries[]?.path' <<<"$plan" | while IFS= read -r rel; do
          [ -e "$worktree/$rel" ] || [ -L "$worktree/$rel" ] && continue
          ignored "$rel" copy || continue
          mkdir -p "$(dirname "$worktree/$rel")"
          cp -Rp "$primary/$rel" "$worktree/$rel" || true
        done
      fi
    '';
  };
  # A dev server an agent starts with `&` leaves its process group the moment
  # the command returns, so nothing tracks it: not the agent, not the pane, and
  # not `wt remove`. Two were found still holding 4GB days after their worktrees
  # were gone. Removing a worktree is the one moment that certainly marks its
  # processes as finished, whoever started them.
  #
  # Only processes without a terminal are stopped. One with a terminal is a
  # shell, editor or agent in a pane, and post-remove's herdr-app close ends those
  # along with the pane. The ancestors of this hook are spared too: that is the
  # shell and agent running `wt remove`, often from inside this worktree.
  wt-reap = pkgs.writeShellApplication {
    name = "wt-reap";
    runtimeInputs = [
      pkgs.lsof
      pkgs.gawk
      pkgs.coreutils
    ];
    text = ''
      worktree="$(realpath "$1")"

      spared=" "
      pid=$$
      while [ -n "$pid" ] && [ "$pid" -gt 1 ]; do
        spared+="$pid "
        pid="$(ps -o ppid= -p "$pid" | tr -d ' ')" || break
      done

      # lsof -F prints one field per line: "p<pid>" opens a process and the
      # "n<path>" after it is that process's working directory.
      targets=()
      while read -r pid; do
        [[ $spared == *" $pid "* ]] && continue
        tty="$(ps -o tty= -p "$pid" 2>/dev/null | tr -d ' ')" || continue
        [ "$tty" = "??" ] || [ "$tty" = "?" ] || continue
        targets+=("$pid")
      done < <(
        lsof -a -d cwd -Fpn 2>/dev/null \
          | awk -v wt="$worktree" '
              /^p/ { pid = substr($0, 2) }
              /^n/ { p = substr($0, 2); if (p == wt || index(p, wt "/") == 1) print pid }
            '
      )

      [ ''${#targets[@]} -gt 0 ] || exit 0
      echo "wt-reap: stopping ''${targets[*]} in $worktree" >&2
      kill -TERM "''${targets[@]}" 2>/dev/null || true

      # workerd ignores SIGTERM, so whatever is still up after a grace period
      # is killed outright.
      for _ in 1 2 3 4 5; do
        alive=()
        for pid in "''${targets[@]}"; do
          kill -0 "$pid" 2>/dev/null && alive+=("$pid")
        done
        [ ''${#alive[@]} -gt 0 ] || exit 0
        sleep 1
      done
      kill -KILL "''${alive[@]}" 2>/dev/null || true
    '';
  };
in
{
  # wt-local-files on PATH too: T3 Code makes its own worktrees, without wt,
  # and runs it from a project script (home-darwin/t3code.nix).
  home.packages = [
    pkgs.worktrunk
    wt-local-files
  ];

  xdg.configFile."worktrunk/config.toml".source = tomlFormat.generate "worktrunk-config.toml" {
    # wt warns on every `config show` while this is unset, because the default
    # is due to change to 2. Its suggested fix, `wt config update`, rewrites
    # this file, which is a read-only link into the store — so it is set here.
    list.json-schema = 2;

    # pre-start, which blocks until it finishes, so the .envrc is trusted
    # before post-start opens a herdr-app space and its shell loads direnv.
    pre-start.direnv = "${lib.getExe wt-direnv} {{ worktree_path }} {{ primary_worktree_path }}";

    # pre-start too: post-start opens the herdr-app space an agent starts in,
    # and the agent reads its local rules and permissions at launch.
    pre-start.local-files = "${lib.getExe wt-local-files} {{ worktree_path }} {{ primary_worktree_path }}";

    # post-start fires once, on creation — not on switching to an existing
    # checkout. The space opens without focus, so the terminal that ran `wt`
    # stays on screen; that is usually an agent still in the middle of its work.
    post-start.herdr = "${wtHerdr} open {{ worktree_path }} {{ branch }}";

    # pre-remove, so the processes are gone before their directory is.
    pre-remove.reap = "${lib.getExe wt-reap} {{ worktree_path }}";

    # post-remove, which runs in the background after the removal. An agent
    # often removes the worktree it is standing in, so this closes the very
    # space that ran `wt`; done from here, the worktree and branch were
    # still removed.
    post-remove.herdr = "${wtHerdr} close {{ worktree_path }}";
  };
}
