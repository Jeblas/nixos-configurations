{ config, lib, pkgs, ... }:
let
  # ANSI colors are all the Linux virtual console can reliably render. This is
  # a host-neutral approximation of the Flexoki dark palette.
  tuigreetTheme = "border=blue;text=white;time=yellow;container=black;title=cyan;prompt=green;input=white;action=blue;button=magenta";

  # Restrict tuigreet's user menu to this host's registered accounts. Without
  # this, NixOS build users (nixbld1.., uid 30001+) appear in the menu.
  userRegistry = (import ../../lib/users.nix).users;
  registeredUid = name:
    (builtins.head (builtins.filter (u: u.userName == name) userRegistry)).uid;
  userMenuUids = map registeredUid config.hostUsers;
  firstUid = if userMenuUids == [ ] then 1000 else builtins.head userMenuUids;
  userMenuMinUid = builtins.foldl' (a: b: if a < b then a else b) firstUid userMenuUids;
  userMenuMaxUid = builtins.foldl' (a: b: if a > b then a else b) firstUid userMenuUids;

  tuigreetArgs = [
    "--time"
    "--time-format '%a %d %b %H:%M'"
    "--width 64"
    "--window-padding 1"
    "--container-padding 2"
    "--prompt-padding 1"
    "--remember"
    "--user-menu"
    "--user-menu-min-uid ${toString userMenuMinUid}"
    "--user-menu-max-uid ${toString userMenuMaxUid}"
    "--theme '${tuigreetTheme}'"
    "--cmd ${pkgs.hyprland}/bin/start-hyprland"
  ];
in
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
        # No --greeting or --issue: keep the login screen host-neutral.
        command = "${pkgs.tuigreet}/bin/tuigreet ${lib.concatStringsSep " " tuigreetArgs}";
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
