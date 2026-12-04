{
  pkgs,
  helpers,
  ...
}:
{
  programs.gh = {
    enable = true;
    # Behind the PR gate; see nix/lib/helpers/gated-gh.nix.
    package = helpers.gatedGh pkgs;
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
