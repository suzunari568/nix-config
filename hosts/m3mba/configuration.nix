# m3mba：Apple Silicon の MacBook Air（nix-darwin）
# inputs と username は flake.nix の specialArgs から受け取る。
{ inputs, username, ... }:
{
  imports = [
    # Homebrew (casks, Mac App Store apps, remaining formulas)
    ./homebrew.nix
    # Keep the Mac awake on AC power for remote access (pmset -c sleep 0)
    ./power.nix
    # macOS Screen Sharing (VNC) for the iPad mini over Tailscale
    ./screen-sharing.nix
    # home-manager as a nix-darwin module
    inputs.home-manager.darwinModules.home-manager
  ];

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  # Existing files are renamed to *.hm-backup instead of being clobbered
  home-manager.backupFileExtension = "hm-backup";
  home-manager.users.${username} = import ./home.nix;
}
