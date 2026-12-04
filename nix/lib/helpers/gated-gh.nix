# gh, with `gh pr create` checked against the review record first: the PR gate
# (codex-review-gate.sh), in front of every agent and checkout on this machine
# rather than inside each agent's hooks. Every other command goes straight
# through.
#
# A helper rather than a let in gh.nix because Claude Code needs the same one:
# its package puts gh first on its own PATH (claude-code/default.nix).
{ pkgs, codexReviewGate }:
let
  gate = pkgs.lib.getExe codexReviewGate;
in
pkgs.symlinkJoin {
  name = "gh-gated-${pkgs.gh.version}";
  paths = [ pkgs.gh ];
  postBuild = ''
    rm "$out/bin/gh"
    cat >"$out/bin/gh" <<EOF
    #!${pkgs.runtimeShell}
    ${gate} pr -- "\$@" || exit
    exec ${pkgs.lib.getExe pkgs.gh} "\$@"
    EOF
    chmod +x "$out/bin/gh"
  '';
  meta.mainProgram = "gh";
}
