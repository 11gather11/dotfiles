{
  pkgs,
  helpers,
  ...
}:
{
  programs.gh = {
    enable = true;
    # Behind the PR gate; see nix/packages/gated-gh.
    package = helpers.gatedGh pkgs;
    gitCredentialHelper.enable = false;

    extensions = [
      pkgs.gh-poi
      pkgs.gh-do
      pkgs.gh-stack
    ];
  };
}
