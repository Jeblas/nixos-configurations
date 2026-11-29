# Desktop applications that have no `programs.*` module in
# modules/home-manager/programs/desktop.nix — ghostty, mpv and vscode come from their
# modules there instead of from this list.
#
# Cross-platform: sourced by home-manager/desktop-base.nix, so everything here
# has to evaluate on macOS too. Linux-only apps live in
# home-manager/packages/desktop-linux.nix.
{ pkgs, excludedPackages ? [ ], ... }:
let
  packages = with pkgs; [
    brave
    # discord
    localsend
    obsidian
    opencode-desktop
    spotify
    signal-desktop
    transmission_4
  ];
in
builtins.filter (p: !(builtins.elem p.pname excludedPackages)) packages
