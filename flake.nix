{
  description = "A flake template for nix-darwin and Determinate Nix";

  # Flake inputs
  inputs = {
    # Stable Nixpkgs (use 0.1 for unstable)
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0";
    # Stable nix-darwin (use 0.1 for unstable)
    nix-darwin = {
      url = "https://flakehub.com/f/nix-darwin/nix-darwin/0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # home-manager (dotfiles / user packages), release matching nixpkgs 26.05
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Determinate 3.* module
    determinate = {
      url = "https://flakehub.com/f/DeterminateSystems/determinate/3";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # ---- ホームラボ（NixOS）用 ----
    # NixOS マシンは Mac とは別の nixpkgs（NixOS のテストを通った安定版チャンネル）を使う。
    # Mac 側の `nix flake update nixpkgs` でサーバーが動かないように、ロックも別にしている。
    nixpkgs-nixos.url = "github:NixOS/nixpkgs/nixos-26.05";
    # base の Chromium にセキュリティ更新を適用するため、ホスト全体とは別に固定する。
    nixpkgs-orca-browser.url = "github:NixOS/nixpkgs/nixos-26.05";
    # claude-code だけ新しいものを使うための nixpkgs-unstable（modules/nixos/orca.nix）。
    # 安定版チャンネルの claude-code は数週間遅れるので、新しいモデルが使えないことがある。
    # システム全体の nixpkgs（nixpkgs-nixos）はこれでは上げない。
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };
  };

  # Flake outputs
  outputs =
    { self, ... }@inputs:
    let
      # The darwin configuration is named after this Mac's hostname (`scutil --get LocalHostName`),
      # so `darwin-rebuild switch --flake /etc/nix-darwin` finds it without `#<name>`.
      hostname = "m3mba";

      # Your system username
      username = "shuya";

      # Your system type (Apple Silicon)
      system = "aarch64-darwin";
    in
    {
      # nix-darwin configuration output
      darwinConfigurations.${hostname} = inputs.nix-darwin.lib.darwinSystem {
        inherit system;
        # hosts/m3mba と modules/darwin のファイルが inputs と username を使えるようにする
        specialArgs = { inherit inputs username; };
        modules = [
          # Add the determinate nix-darwin module
          inputs.determinate.darwinModules.default
          # Apply the modules output by this flake
          self.darwinModules.base
          self.darwinModules.determinateNixConfig
          # このMac固有の設定（Homebrew、home-manager）
          ./hosts/m3mba/configuration.nix
        ];
      };

      # ホームラボの NixOS マシン（docs/homelab.md）
      #   base：node1、壊さない土台（dynabook GX83/MLE）
      #   lab ：node2、壊していい実験機（Dell Inspiron 7300）
      nixosConfigurations =
        let
          mkHost =
            host:
            inputs.nixpkgs-nixos.lib.nixosSystem {
              specialArgs = { inherit inputs username; };
              modules = [
                inputs.disko.nixosModules.disko
                ./modules/nixos/common.nix
                ./hosts/${host}/configuration.nix
              ];
            };
        in
        {
          base = mkHost "base";
          lab = mkHost "lab";
        };

      # nix-darwin module outputs
      darwinModules = {
        # Some base configuration
        base = ./modules/darwin/base.nix;
        # Determinate Nix configuration
        determinateNixConfig = ./modules/darwin/determinate-nix.nix;
        # Add other module outputs here
      };

      # Development environment
      devShells.${system}.default =
        let
          pkgs = import inputs.nixpkgs { inherit system; };
        in
        pkgs.mkShellNoCC {
          packages = with pkgs; [
            # Shell script for applying the nix-darwin configuration.
            # Run this to apply the configuration in this flake to your macOS system.
            (writeShellApplication {
              name = "apply-nix-darwin-configuration";
              runtimeInputs = [
                # Make the darwin-rebuild package available in the script
                inputs.nix-darwin.packages.${system}.darwin-rebuild
              ];
              text = ''
                echo "> Applying nix-darwin configuration..."

                echo "> Running darwin-rebuild switch as root..."
                sudo darwin-rebuild switch --flake ".#${hostname}"
                echo "> darwin-rebuild switch was successful ✅"

                echo "> macOS config was successfully applied 🚀"
              '';
            })

            self.formatter.${system}
          ];
        };

      # Nix formatter

      # This applies the formatter that follows RFC 166, which defines a standard format:
      # https://github.com/NixOS/rfcs/pull/166

      # To format all Nix files:
      # git ls-files -z '*.nix' | xargs -0 -r nix fmt
      # To check formatting:
      # git ls-files -z '*.nix' | xargs -0 -r nix develop --command nixfmt --check
      formatter.${system} = inputs.nixpkgs.legacyPackages.${system}.nixfmt;
    };
}
