# Shell wrappers that need per-user values (home directory, theme palette).
# They are not added to the nixpkgs overlay: a module imports this file with
# its own `config` and `theme`, then lists the result in `home.packages`.
{ pkgs, lib, config, theme }:
let
  autoArgs = pkgs // {
    inherit config theme;
    homeDirectory = config.home.homeDirectory;
  };
  callPackage = lib.callPackageWith autoArgs;
in
{
  disk-menu = callPackage ./disk-menu.nix { };
  flexoki-toggle = callPackage ./flexoki-toggle.nix { };
  flexoki-theme-status = callPackage ./flexoki-theme-status.nix { };
  hypr-power-menu = callPackage ./hypr-power-menu.nix { };
  hypr-screenshot = callPackage ./hypr-screenshot.nix { };
}
