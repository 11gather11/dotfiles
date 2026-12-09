{
  home.stateVersion = "25.11";

  programs.home-manager.enable = true;

  xdg.enable = true;

  home.sessionVariables = {
    LC_ALL = "en_US.UTF-8";
    BASH_SILENCE_DEPRECATION_WARNING = "1";
    EDITOR = "nvim";
    GIT_EDITOR = "nvim";
    VISUAL = "nvim";
    MANPAGER = "nvim -c ASMANPAGER -";
    GHQ_SELECTOR = "fzf";
    GHQ_SELECTOR_OPTS = "--height 40% --reverse --preview 'eza --tree --level=2 --git-ignore --color=always --icons {} 2>/dev/null || ls {}'";
    FZF_DEFAULT_COMMAND = ''rg --files --hidden --follow --no-messages --glob "!.git/*"'';
    FZF_DEFAULT_OPTS = "--extended --cycle --select-1 --height 40% --reverse --border";
    FZF_CTRL_R_OPTS = "--preview 'echo {}' --preview-window down:3:hidden:wrap --bind '?:toggle-preview'";
  };
}
