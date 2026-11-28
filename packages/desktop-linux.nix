# Linux-only additions to packages/desktop.nix: the file manager, the image
# viewer and the CLI tools a Linux desktop wants but a Mac gets from elsewhere
# (or not at all).
#
# Sourced by home-manager/desktop-linux.nix, which the standalone Ubuntu image
# and the NixOS desktop hosts both use.
{ pkgs, ... }:

with pkgs;[
    disktree
    nautilus
    feh
    lsof
    usbutils
]
