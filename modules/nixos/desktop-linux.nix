{ config, pkgs, ... }:
{
  imports = [
    ./base.nix
    ../services/power.nix
    ./sound.nix # TODO config may be dependent on hardware devices
  ];

  # Adds the Linux desktop layer on top of base's.
  homeLayers = [ ../home-manager/desktop-linux.nix ];

  # Configure keymap in X11
  services.xserver = {
    enable = true;
    xkb.layout = "us";
    xkb.variant = "";
  };

  security.polkit.enable = true;

  # Don't let a stuck desktop app scope hold shutdown for systemd's 90s
  # default (as the opencode scope did on 2026-11-28).
  systemd.settings.Manager.DefaultTimeoutStopSec = "20s";

  # Fixes remote VSCode server and allows for VSCode extensions
  programs.nix-ld.enable = true;

  programs.dconf.enable = true;

  fonts = {
    packages = with pkgs; [
      nerd-fonts.hack
      roboto
      roboto-mono
      noto-fonts-color-emoji
    ];
    enableDefaultPackages = true;
    fontconfig = {
      enable = true;
      antialias = true;
      defaultFonts = {
        serif = [ "Hack" ];
        sansSerif = [ "Hack" ];
        emoji = [ "Noto Color Emoji" "Noto Emoji" ];
      };
      hinting = {
        enable = true;
        style = "medium";
      };
      subpixel = {
        rgba = "vrgb";
        lcdfilter = "none";
      };
    };
  };

  environment.systemPackages = [
    pkgs.qt6Packages.qt6ct
  ];

  # udisksd is only the mechanism: it mounts nothing by itself, it exposes
  # mount/unmount over D-Bus. The session daemon that acts on insert is
  # udiskie, enabled per user in modules/home-manager/programs/hyprland.nix
  # (services.udiskie) — it is no longer installed here.
  services.udisks2.enable = true;
  # Mount shared under /media (root:root 0775) instead of the ACL-controlled
  # /run/media/$USER/... — see the option's name; it does not mount anything.
  services.udisks2.mountOnMedia = true;
  environment.sessionVariables.NIXOS_OZONE_WL = "1";
}
