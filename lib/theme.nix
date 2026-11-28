# Flexoki — an inky color scheme by Steph Ango. <https://stephango.com/flexoki>
#
# Single source of truth for every theme color *and* font in this repository:
#   modules/home-manager/programs/desktop.nix       - Ghostty, VS Code
#   modules/home-manager/programs/desktop-linux.nix - GTK, qt6ct, cursor
#   modules/home-manager/programs/hyprland.nix      - wofi, waybar, mako
#   modules/home-manager/programs/base.nix          - neovim (:terminal colors, GUI font)
# configs/hypr/hyprland.lua cannot interpolate Nix, so its dark *and* light
# border/shadow colors live in a hand-copied `themes` table there, marked
# "keep in sync with lib/theme.nix".
# The official GTK and qt6ct ports are pinned in pkgs/flexoki-gtk/default.nix —
# only their *selection* is decided here.
#
# Scales: the full base scale plus the standard accent values (400 for dark
# themes, 600 for light themes). The role names at the bottom are the official
# dark-theme mapping, see <https://stephango.com/flexoki#mappings>.
rec {
  paper = "#fffcf0"; # lightest value in the palette (base-000)
  black = "#100f0f"; # darkest value in the palette

  base = {
    "50" = "#f2f0e5";
    "100" = "#e6e4d9";
    "150" = "#dad8ce";
    "200" = "#cecdc3";
    "300" = "#b7b5ac";
    "400" = "#9f9d96";
    "500" = "#878580";
    "600" = "#6f6e69";
    "700" = "#575653";
    "800" = "#403e3c";
    "850" = "#343331";
    "900" = "#282726";
    "950" = "#1c1b1a";
  };

  red = {
    "400" = "#d14d41"; # dark-theme accent: error text
    "600" = "#af3029";
  };
  orange = {
    "400" = "#da702c"; # dark-theme accent: warning text
    "600" = "#bc5215";
  };
  yellow = {
    "400" = "#d0a215";
    "600" = "#ad8301";
  };
  green = {
    "400" = "#879a39";
    "600" = "#66800b";
  };
  cyan = {
    "400" = "#3aa99f"; # dark-theme accent: links, active states
    "600" = "#24837b";
  };
  blue = {
    "400" = "#4385be";
    "600" = "#205ea6";
  };
  purple = {
    "400" = "#8b7ec8";
    "600" = "#5e409d";
  };
  magenta = {
    "400" = "#ce5d97";
    "600" = "#a02f6f";
  };

  # Dark-theme roles
  bg = black; # main background
  bg2 = base."950"; # secondary background
  ui = base."900"; # borders
  ui2 = base."850"; # hovered borders
  ui3 = base."800"; # active borders
  tx3 = base."700"; # faint text (comments)
  tx2 = base."500"; # muted text
  tx = base."200"; # primary text

  # The 16 ANSI colors for terminal emulators, in
  # `black red green yellow blue magenta cyan white` order.
  ansi = {
    # Dark: normal uses the 600 accents, bright the 400s, following the
    # official Alacritty port. Bright black is base-600 instead of `black`
    # so dim text stays visible on the black background.
    dark = {
      normal = [ black red."600" green."600" yellow."600" blue."600" magenta."600" cyan."600" paper ];
      bright = [ base."600" red."400" green."400" yellow."400" blue."400" magenta."400" cyan."400" paper ];
    };
    # Light: the official port uses the 400 accents for both rows.
    light = {
      normal = [ black red."400" green."400" yellow."400" blue."400" magenta."400" cyan."400" paper ];
      bright = [ black red."400" green."400" yellow."400" blue."400" magenta."400" cyan."400" paper ];
    };
  };

  # One family per role. Sizes stay per surface because they are tuned
  # separately (13px bar, 10px notifications, ...).
  font = {
    mono = "Hack Nerd Font"; # terminals, bar, menus, editor
    sans = "Noto Sans"; # GTK/Qt UI text
    css = "\"${font.mono}\", monospace"; # CSS font-family form of `mono`
    size = {
      terminal = 11; # Ghostty, VS Code's integrated terminal
      bar = 13; # waybar
      menu = 13; # wofi
      notify = 10; # mako
      ui = 10; # GTK/Qt interface text
      editor = 14; # VS Code editor, GUI neovim
    };
  };
}
