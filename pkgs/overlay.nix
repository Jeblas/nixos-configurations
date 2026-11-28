# Add the local package set to nixpkgs. Applied from modules/nixos/nixpkgs.nix for
# NixOS hosts and directly in flake.nix for standalone Home Manager profiles.
final: _prev:
import ./default.nix {
  pkgs = final;
}
