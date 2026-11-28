# Desktop layer: builds on base.nix with the desktop package list and the
# user-level desktop configuration.
#
# Pure HM module — see base.nix for how the layers reach each side (NixOS
# hosts via nixos.nix, standalone images via flake.nix's `homeConfigurations`).
{ pkgs, config, ... }:
{
  imports = [
    ./base.nix
    ./programs/desktop.nix
  ];

  home.packages = import ../../home-manager/packages/desktop.nix {
    inherit pkgs;
    excludedPackages = config.myConfig.desktopPackageExcludes;
  };
}
