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

  # hyprlock's binary and config come from the home-manager layer. PAM lives
  # here: without a service of the same name, hyprlock accepts no password.
  security.pam.services.hyprlock = { };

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
