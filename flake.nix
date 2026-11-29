{
  description = "NixOS system configurations for a variety of machines";

  # nixConfig = {
  #   extra-substituters = [
  #     # "https://smos.cachix.org"
  #     # "https://feedback.cachix.org"
  #   ];
  #   extra-trusted-public-keys = [
  #     # "smos.cachix.org-1:YOs/tLEliRoyhx7PnNw36cw2Zvbw5R0ASZaUlpUv+yM="
  #     # "feedback.cachix.org-1:8PNDEJ4GTCbsFUwxVWE/ulyoBMDqqL23JA44yB0j1jI="
  #   ];
  # };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nixos-hardware.url = "github:NixOS/nixos-hardware";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, nixos-hardware, home-manager }:
    let
      commonModules = [
        home-manager.nixosModules.home-manager
      ];

      primaryUser = (builtins.head (import ./lib/users.nix).users).userName;
    in
    {
      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixpkgs-fmt;

      # --- Standalone Home Manager images -----------------------------------
      # For machines that are not NixOS (macOS, Ubuntu).
      #   build:   nix build .#homeConfigurations.jeblas-ubuntu.activationPackage
      #   switch:  home-manager switch --flake .#jeblas-ubuntu   (HM CLI needed)
      homeConfigurations = {
        # macOS (Apple Silicon MacBook Air)
        "${primaryUser}-macos" = home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            system = "aarch64-darwin";
            config.allowUnfree = true;
            overlays = [ (import ./pkgs/overlay.nix) ];
          };
          modules = [
            # Profile layer: the desktop layer, which chains down to base —
            # modules/home-manager/programs/{base,desktop}.nix,
            # home-manager/packages/{common,desktop}.nix and home.stateVersion.
            ./modules/home-manager/desktop-base.nix
            ({ pkgs, config, ... }: {
              home = {
                username = primaryUser;
                homeDirectory = "/Users/${primaryUser}";
                backupFileExtension = "hm.bkp";
                # Homebrew lives outside the Nix store on macOS and is not
                # guaranteed to be on the PATH of a login shell, so add its
                # prefix here. (hm-session-vars.sh is sourced from ~/.profile.)
                sessionPath = [ "/opt/homebrew/bin" ];
              };
              # typescript-vim (programs.neovim) and vscode
              # (programs.vscode) are unfree; the pkgs import above sets this
              # too, but keep it here so the module is self-contained.
              nixpkgs.config.allowUnfree = true;
              # The layer already contributes home-manager/packages/common.nix,
              # so this is only the macOS-specific extras on top of it.
              home.packages = import ./home-manager/packages/darwin.nix {
                inherit pkgs;
                excludedPackages = config.myConfig.desktopPackageExcludes;
              };
            })
            ({ pkgs, ... }: {
              home.packages = with pkgs; [
                # iina
                cloudflared
                cloudflare-warp
              ];
            })
          ];
        };

        # Ubuntu laptop (x86_64-linux)
        "${primaryUser}-ubuntu" = home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            system = "x86_64-linux";
            config.allowUnfree = true;
            overlays = [ (import ./pkgs/overlay.nix) ];
          };
          modules = [
            # Profile layer: the Linux desktop layer, which chains down through
            # desktop-base to base —
            # modules/home-manager/programs/{base,desktop,desktop-linux}.nix,
            # home-manager/packages/{common,desktop,desktop-linux}.nix, the
            # wallpapers and home.stateVersion.
            ./modules/home-manager/desktop-linux.nix
            {
              home = {
                username = primaryUser;
                homeDirectory = "/home/${primaryUser}";
                backupFileExtension = "hm.bkp";
              };
              # typescript-vim (programs.neovim) and vscode
              # (programs.vscode) are unfree; the pkgs import above sets this
              # too, but keep it here so the module is self-contained.
              nixpkgs.config.allowUnfree = true;
              # Per-profile package exclusions use pnames from
              # home-manager/packages/*.nix. For example,
              # `myConfig.desktopPackageExcludes = [ "brave" ];` drops Brave
              # from this Ubuntu profile only.
            }
          ];
        };
      };

      nixosConfigurations = {
        tigris = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { nixpkgsSrc = nixpkgs; inherit nixos-hardware; hostName = "Tigris"; };

          modules = commonModules ++ [
            ./hosts/tigris
            ./modules/nixos/desktop-hyprland.nix
            ./modules/nixos/users.nix

            # Users from lib/users.nix present on this host.
            { hostUsers = [ "jeblas" ]; }

            ./modules/services/printing.nix
            ./modules/services/virtualization.nix
            {
              system.stateVersion = "23.11";
            }
          ];
        };

        # Framework Laptop 13, AMD Ryzen AI 300 series.
        framework13 = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { nixpkgsSrc = nixpkgs; inherit nixos-hardware; hostName = "framework"; };

          modules = commonModules ++ [
            ./hosts/framework13
            ./modules/nixos/desktop-hyprland.nix
            ./modules/nixos/users.nix

            # Users from lib/users.nix present on this host.
            { hostUsers = [ "jeblas" ]; }
          ];
        };

        rpi2 = nixpkgs.lib.nixosSystem {
          specialArgs = { nixpkgsSrc = nixpkgs; inherit nixos-hardware; hostName = "rpi2"; };
          system = "armv7l-linux";
          modules = commonModules ++ [
            ./hosts/rpi2
            ./modules/nixos/base.nix
            ./modules/nixos/users.nix

            # Users from lib/users.nix present on this host.
            { hostUsers = [ "jeblas" ]; }
          ];
        };

        rpi5 = nixpkgs.lib.nixosSystem {
          system = "aarch64-linux";
          specialArgs = { nixpkgsSrc = nixpkgs; inherit nixos-hardware; hostName = "rpi5"; };
          modules = commonModules ++ [
            ./hosts/rpi5
            ./modules/nixos/base.nix
            ./modules/nixos/users.nix

            # Users from lib/users.nix present on this host.
            { hostUsers = [ "jeblas" ]; }
          ];
        };
      };
    };
}
