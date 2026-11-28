# Linux-only additions to home-manager/packages/desktop.nix: the file manager, the image
# viewer and the CLI tools a Linux desktop wants but a Mac gets from elsewhere
# (or not at all).
#
# Sourced by home-manager/desktop-linux.nix, which the standalone Ubuntu image
# and the NixOS desktop hosts both use.
{ pkgs, excludedPackages ? [ ], ... }:
let
  packages = with pkgs; [
    disktree
    nautilus
    gvfs # network://, SMB/NFS/DAV backends for Nautilus' Network tab
    feh
    lsof
    usbutils
    bluetui
    signed # Omarchy's PDF signer; built in pkgs/signed
  ];
in
builtins.filter (p: !(builtins.elem p.pname excludedPackages)) packages
