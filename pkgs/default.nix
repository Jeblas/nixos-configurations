# Local package set, laid out like a small nixpkgs:
#   - <name>/default.nix holds each application's derivation and source pin
#   - wrappers/ holds shell wrappers that close over user config
#
# overlay.nix exposes the built packages as pkgs.<name> to both NixOS hosts
# (modules/nixos/nixpkgs.nix) and standalone homeConfigurations (flake.nix).
{ pkgs, lib ? pkgs.lib }:
let
  callPackage = lib.callPackageWith pkgs;
in
{
  flexoki-gtk = callPackage ./flexoki-gtk { };
  signed = callPackage ./signed { };
}
