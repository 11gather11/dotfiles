{ pkgs, ... }:
{
  home.packages = with pkgs; [
    # 1Password (on macOS, managed via nix-darwin programs._1password*)
    _1password-cli
    _1password-gui

    plemoljp-nf
  ];

  fonts.fontconfig.enable = true;
}
