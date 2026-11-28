# Linux desktop layer: builds on home-manager/desktop-base.nix with the
# Linux-only desktop configuration (GTK, qt6ct, wallpapers).
#
# Pure HM module — see home-manager/base.nix.
{ pkgs, config, ... }:
{
  imports = [
    ./desktop-base.nix
    ../settings/programs/desktop-linux.nix
  ];

  home.file = {
    "Pictures/Wallpapers" = {
      source = ../resources/wallpapers;
      recursive = true;
    };
  };

  home.packages = import ./packages/desktop-linux.nix {
    inherit pkgs;
    excludedPackages = config.myConfig.desktopPackageExcludes;
  };
}
