{ config, pkgs, ... }:
{
  imports = [
    ./desktop-linux.nix
  ];

  # Adds the Hyprland layer on top of the Linux desktop one.
  homeLayers = [ ../home-manager/hyprland-desktop.nix ];

  programs.hyprland = {
    enable = true;
    xwayland.enable = true;
  };

  services.greetd = {
    enable = true;
    useTextGreeter = true;
    settings = {
      default_session = {
        command = "${pkgs.tuigreet}/bin/tuigreet --time --cmd ${pkgs.hyprland}/bin/start-hyprland";
        # command = "${pkgs.hyprland}/bin/start-hyprland";
        # The primary user: first entry of the host's hostUsers.
        user = builtins.head config.hostUsers;
      };
    };
  };

  environment.systemPackages = [
    pkgs.wofi
    pkgs.waybar
    pkgs.hyprpaper
    pkgs.hyprpolkitagent
    pkgs.mako
    pkgs.tuigreet
  ];
}
