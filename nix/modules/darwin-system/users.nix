{
  pkgs,
  username,
  homedir,
  ...
}:
{
  # Set primary user for homebrew
  system.primaryUser = username;

  # Define user
  users.users.${username} = {
    home = homedir;
    shell = pkgs.zsh;
    ignoreShellProgramCheck = true;
  };

  # Add zsh to system shells
  environment.shells = [ pkgs.zsh ];
}
