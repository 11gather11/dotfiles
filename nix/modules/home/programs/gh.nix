{
  pkgs,
  lib,
  helpers,
  ...
}:
let
  # gh, with `gh pr create` checked against the review record first: the PR
  # gate (codex-review-gate.sh), in front of every agent and checkout on this
  # machine rather than inside each agent's hooks. Every other command goes
  # straight through.
  gate = lib.getExe (helpers.codexReviewGate pkgs);
  gatedGh = pkgs.symlinkJoin {
    name = "gh-gated-${pkgs.gh.version}";
    paths = [ pkgs.gh ];
    postBuild = ''
      rm "$out/bin/gh"
      cat >"$out/bin/gh" <<EOF
      #!${pkgs.runtimeShell}
      ${gate} pr -- "\$@" || exit
      exec ${lib.getExe pkgs.gh} "\$@"
      EOF
      chmod +x "$out/bin/gh"
    '';
    meta.mainProgram = "gh";
  };
in
{
  programs.gh = {
    enable = true;
    package = gatedGh;
    gitCredentialHelper.enable = false;

    extensions = [
      # Extensions available in nixpkgs
      pkgs.gh-markdown-preview
      pkgs.gh-dash
      pkgs.gh-poi
      pkgs.gh-notify
      pkgs.gh-do
      pkgs.gh-stack

      # Custom extensions from overlay
    ];
  };
}
