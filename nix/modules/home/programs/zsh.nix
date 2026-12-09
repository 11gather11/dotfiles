{
  config,
  lib,
  pkgs,
  ...
}:
let
  toolHooks = pkgs.runCommand "zsh-tool-hooks.zsh" { } ''
    {
      ${lib.getExe pkgs.zoxide} init zsh
      ${lib.getExe pkgs.worktrunk} config shell init zsh
      printf 'export LS_COLORS=%q\n' "$(${lib.getExe pkgs.vivid} generate catppuccin-mocha)"
    } > "$out"
  '';

  direnvInstantHook = pkgs.runCommand "zsh-direnv-instant.zsh" { } ''
    ${lib.getExe config.programs.direnv-instant.package} hook zsh > "$out"
  '';
in
{
  programs.zsh = {
    enable = true;
    dotDir = "${config.xdg.configHome}/zsh";
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    shellAliases = {
      vim = "nvim";
      rm = "trash";
    };

    envExtra = ''
      # Agents run their commands through zsh, where a leading `=` expands to a
      # command's path: `echo ===` fails with "== not found" instead of printing.
      setopt NO_EQUALS

      typeset -U path PATH
      path=(
        "$HOME/.local/bin"
        "/etc/profiles/per-user/$USER/bin"
        "$HOME/.local/state/home-manager/gcroots/current-home/home-path/bin"
        "/run/current-system/sw/bin"
        ${lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''"/opt/homebrew/bin"''}
        $path
      )

      ${lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
        if _xcode=$(/usr/bin/xcode-select -p 2>/dev/null); then
          path=( ''${path:#"$_xcode/usr/bin"} "$_xcode/usr/bin" )
        fi
        unset _xcode

        # Apple's xcrun by absolute path so a Nix apple-sdk xcrun cannot shadow it.
        if _sdk_path=$(/usr/bin/xcrun --sdk macosx --show-sdk-path 2>/dev/null); then
          export SDKROOT="$_sdk_path"
        fi
        unset _sdk_path
      ''}

      # Enter the project dev environment in non-interactive zsh invocations (e.g.
      # agent-spawned shells), which never reach the interactive direnv hook.
      # SKIP_DIRENV keeps a reader, such as a code review, out of a shellHook that
      # would write to the tree.
      if [[ ! -o interactive ]] && [[ -z "''${SKIP_DIRENV:-}" ]] && (( $+commands[direnv] )) && [[ -f .envrc ]]; then
        eval "$(direnv export zsh)"
      fi
    '';

    initContent = ''
      source ${toolHooks}

      # SKIP_DIRENV keeps a code-review shell snapshot out of a project shellHook.
      if [[ -z "''${SKIP_DIRENV:-}" ]]; then
        source ${direnvInstantHook}
      fi

      # tirith's Enter binding breaks T3 Code project scripts, so skip it inside
      # T3 Code threads.
      if [[ -z "''${T3CODE_THREAD_ID:-}" ]] && (( $+commands[tirith] )); then
        eval "$(tirith init --shell zsh)"
      fi

      stty stop undef
      stty start undef

      # Pick a GitHub account, then one of its repositories, and clone it into
      # that account's ghq root.
      gh-q() {
        local account work_account root repo query
        account=$(
          gh auth status --json hosts --jq '.hosts["github.com"][] | .login' \
            | fzf --height 20% --reverse --prompt 'account> '
        )
        [[ -n "$account" ]] || return 0

        work_account=$(git config --file "$HOME/.gitconfig.work" --get user.name 2>/dev/null)
        if [[ -z "$work_account" ]]; then
          echo "gh-q: no work account in ~/.gitconfig.work" >&2
          return 1
        fi

        root="$HOME/ghq"
        [[ "$account" = "$work_account" ]] && root="$HOME/ghq-work"

        query='query ($owner: String!, $endCursor: String) {
          repositoryOwner(login: $owner) {
            repositories(first: 30, after: $endCursor) {
              pageInfo { hasNextPage endCursor }
              nodes { nameWithOwner }
            }
          }
        }'

        repo=$(
          GH_TOKEN="$(gh auth token --user "$account")" \
            gh api graphql \
              --paginate \
              --field "owner=$account" \
              -f "query=$query" \
              --jq '.data.repositoryOwner.repositories.nodes[].nameWithOwner' \
            | fzf --height 40% --reverse --prompt "$account> "
        )
        [[ -n "$repo" ]] || return 0

        GHQ_ROOT="$root" ghq get "$repo" || return 1
        cd -- "$root/github.com/$repo"
      }
    '';
  };

  # Replace legacy hand-linked ~/.zshenv cleanly on first switch.
  home.file.".zshenv".force = true;
}
