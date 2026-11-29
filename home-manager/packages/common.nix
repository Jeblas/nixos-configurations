# Packages shared across every system (linux, darwin, server, desktop).
#
# Applications that have a `programs.*` module in modules/home-manager/programs/
# are deliberately absent — git, neovim, opencode and tmux come from their
# modules in modules/home-manager/programs/base.nix, and listing them here as well would put them
# in home.packages twice.
{ pkgs, excludedPackages ? [ ], ... }:
let
  packages = with pkgs; [
    bat
    btop
    curl
    # eza
    fastfetch
    fd
    fzf
    htop
    iperf3
    lazydocker
    lazygit
    less
    nnn
    p7zip
    picocom
    # ripgrep
    simple-http-server
    # starship
    # tailscale
    tree
    unzip
    wget
    which
    zip
    # zoxide
  ];
in
builtins.filter (p: !(builtins.elem p.pname excludedPackages)) packages
