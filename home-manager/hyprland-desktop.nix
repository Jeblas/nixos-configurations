# Hyprland layer: builds on home-manager/desktop-linux.nix with the Hyprland
# session configuration (wofi, waybar, mako, hyprlock, hypridle, hyprsunset,
# hyprland.lua).
#
# Pure HM module — see home-manager/base.nix.
{ ... }:
{
  imports = [
    ./desktop-linux.nix
    ../settings/programs/hyprland.nix
  ];
}
