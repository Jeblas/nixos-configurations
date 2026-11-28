{ config, pkgs, lib, ... }:
{
  imports = [
    ../settings/networking.nix
    # TODO ../settings/gpg.nix
    ../settings/localization.nix
    ../settings/nix.nix
    ../settings/nixpkgs.nix
    ../settings/services/ssh.nix
    ../settings/services/avahi.nix
    ../settings/services/podman.nix
    ../home-manager/nixos.nix
  ];

  # The profile every user on this host gets.
  homeLayers = [ ../home-manager/base.nix ];
}
