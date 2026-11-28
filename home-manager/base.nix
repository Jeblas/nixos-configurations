# Base layer: the Home Manager profile every host shares.
#
# A *pure* Home Manager module — no `home-manager.users` nesting — so it is
# imported from both sides:
#   - NixOS hosts: home-manager/nixos.nix puts it under
#     `home-manager.users.<name>` for every user in `hostUsers`
#   - standalone images: flake.nix's `homeConfigurations` list it directly
#
# Layers chain (desktop-base → base), so importing one layer brings the ones
# below it. The module system deduplicates a file reached from several places.
#
#   settings/programs/base.nix      - programs.* for every host
#   settings/programs/desktop.nix   - added by home-manager/desktop-base.nix
#   settings/programs/hyprland.nix  - added by home-manager/hyprland-desktop.nix
{ pkgs, lib, config, ... }:
{
  options.myConfig.desktopPackageExcludes = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = ''
      Package pnames to omit from the lists in home-manager/packages/*.nix
      for this profile. Set it in a homeConfiguration or host module, e.g.
      [ "brave" ].
    '';
  };

  imports = [
    ../settings/programs/base.nix
  ];

  config = {
    # Keep this in sync with the release you first activated Home Manager with.
    home.stateVersion = "26.11";

    home.packages = import ./packages/common.nix {
      inherit pkgs;
      excludedPackages = config.myConfig.desktopPackageExcludes;
    };
  };
}
