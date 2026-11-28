# Desktop applications that have no `programs.*` module in
# settings/programs/desktop.nix — ghostty, mpv and vscode come from their
# modules there instead of from this list.
#
# Cross-platform: sourced by home-manager/desktop-base.nix, so everything here
# has to evaluate on macOS too. Linux-only apps live in
# packages/desktop-linux.nix.
{ pkgs, ... }:

with pkgs;[
    brave
    localsend
    obsidian
    spotify
    signal-desktop
    opencode-desktop
    # discord
]
