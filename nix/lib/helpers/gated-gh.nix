# gh, behind two checks that apply to every agent and shell on this machine:
# 1. `gh pr create` goes through the PR gate (codex-review-gate.sh).
# 2. GH_TOKEN is resolved for the account that owns the current directory
#    (~/ghq-work/* -> ~/.gitconfig.work, everywhere else -> global git config),
#    unless `gh auth` is invoked or GH_TOKEN is already set.
#
# A helper rather than a let in gh.nix because Claude Code needs the same one:
# its package puts gh first on its own PATH (claude-code/default.nix).
{ pkgs, codexReviewGate }:
let
  gate = pkgs.lib.getExe codexReviewGate;
  gh = pkgs.lib.getExe pkgs.gh;
  git = pkgs.lib.getExe pkgs.git;
in
pkgs.symlinkJoin {
  name = "gh-gated-${pkgs.gh.version}";
  paths = [ pkgs.gh ];
  postBuild = ''
    rm "$out/bin/gh"
    cat >"$out/bin/gh" <<'EOF'
    #!${pkgs.runtimeShell}
    ${gate} pr -- "$@" || exit

    if [ "''${1:-}" != "auth" ] && [ -z "''${GH_TOKEN:-}" ]; then
      case "$PWD" in
        "$HOME/ghq-work"|"$HOME/ghq-work/"*)
          account=$(${git} config --file "$HOME/.gitconfig.work" --get user.name 2>/dev/null || true)
          if [ -z "$account" ]; then
            echo "gh: no work account in ~/.gitconfig.work" >&2
            exit 1
          fi
          ;;
        *)
          account=$(${git} config --global --get user.name 2>/dev/null || true)
          ;;
      esac

      if [ -z "$account" ]; then
        echo "gh: cannot tell which account this tree belongs to" >&2
        exit 1
      fi

      token=$(${gh} auth token --user "$account" 2>/dev/null || true)
      if [ -z "$token" ]; then
        echo "gh: no token for $account — run \`gh auth login --user $account\`" >&2
        exit 1
      fi
      export GH_TOKEN="$token"
    fi

    exec ${gh} "$@"
    EOF
    chmod +x "$out/bin/gh"
  '';
  meta.mainProgram = "gh";
}
