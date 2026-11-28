# macOS-specific additions to packages/common.nix.
#
# Extras only: home-manager/base.nix already contributes packages/common.nix
# to the profile, so repeating it here would put every common package into
# home.packages twice.
{ pkgs, ... }:

with pkgs; [
  # GNU equivalents that macOS lacks by default
  coreutils
  gnumake
]
