{ config, pkgs, lib, ... }:
{
  imports = [
    ./networking.nix
    # TODO ./gpg.nix
    ./localization.nix
    ./nix.nix
    ./nixpkgs.nix
    ../services/ssh.nix
    ../services/avahi.nix
    ../services/podman.nix
    ../home-manager/nixos.nix
  ];

  # The profile every user on this host gets.
  homeLayers = [ ../home-manager/base.nix ];
}
