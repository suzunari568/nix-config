# Mac 共通の基本設定（flake.nix の darwinModules.base として公開）
# username は flake.nix の specialArgs から受け取る。
{
  config,
  pkgs,
  lib,
  username,
  ...
}:
{
  # Required for nix-darwin to work
  system.stateVersion = 1;

  system.primaryUser = username;

  users.users.${username} = {
    name = username;
    home = "/Users/${username}";
    # See the reference docs for more on user config:
    # https://nix-darwin.github.io/nix-darwin/manual/#opt-users.users
  };

  # Other configuration parameters
  # See here: https://nix-darwin.github.io/nix-darwin/manual
  system.defaults = {
    dock = {
      autohide = true;
      show-recents = false;
    };

    finder = {
      ShowPathbar = true;
      AppleShowAllExtensions = true;
    };

    screencapture = {
      target = "clipboard";
    };
  };
}
