# Desktop layer: builds on home-manager/base.nix with the desktop package
# list and the user-level desktop configuration.
#
# Pure HM module — see home-manager/base.nix for how the layers reach each
# side (NixOS hosts via home-manager/nixos.nix, standalone images via
# flake.nix's `homeConfigurations`).
{ pkgs, config, ... }:
{
  imports = [
    ./base.nix
    ../settings/programs/desktop.nix
  ];

  home.packages = import ./packages/desktop.nix {
    inherit pkgs;
    excludedPackages = config.myConfig.desktopPackageExcludes;
  };
}
