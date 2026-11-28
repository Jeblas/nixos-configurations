# Linux desktop layer: builds on desktop-base.nix with the Linux-only desktop
# configuration (GTK, qt6ct, wallpapers).
#
# Pure HM module — see base.nix.
{ pkgs, config, ... }:
{
  imports = [
    ./desktop-base.nix
    ./programs/desktop-linux.nix
  ];

  home.file = {
    "Pictures/Wallpapers" = {
      source = ../../resources/wallpapers;
      recursive = true;
    };
  };

  home.packages = import ../../home-manager/packages/desktop-linux.nix {
    inherit pkgs;
    excludedPackages = config.myConfig.desktopPackageExcludes;
  };
}
