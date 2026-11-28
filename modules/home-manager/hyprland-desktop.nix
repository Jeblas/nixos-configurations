# Hyprland layer: builds on desktop-linux.nix with the Hyprland session
# configuration (wofi, waybar, mako, hyprlock, hypridle, hyprsunset,
# hyprland.lua).
#
# Pure HM module — see base.nix.
{ ... }:
{
  imports = [
    ./desktop-linux.nix
    ./programs/hyprland.nix
  ];
}
