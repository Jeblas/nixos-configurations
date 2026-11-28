{ config, pkgs, lib, ... }:
let
  theme = import ../theme/flexoki.nix;

  # Official Flexoki ports for GTK and qt6ct, fetched from the palette's repo
  # <https://github.com/kepano/flexoki>. Only their *use* is decided here; the
  # colors themselves live in settings/theme/flexoki.nix.
  flexokiSrc = pkgs.fetchFromGitHub {
    owner = "kepano";
    repo = "flexoki";
    rev = "8d723bac4a9ac46adfdf99d42155286977aac72a";
    hash = "sha256-IxnvoZ9hGEvwq/PBbHTL5L2a2kxMSXSINIfd5Dg9ttA=";
  };

  # The GTK port is a complete theme directory (index.theme + gtk-3.0/ +
  # gtk-4.0/, a fork of adw-gtk3); gtk.theme expects share/themes/<name>.
  flexoki-gtk = pkgs.stdenv.mkDerivation {
    pname = "flexoki-gtk";
    version = "unstable-2026-03-07";
    src = "${flexokiSrc}/gtk";
    dontConfigure = true;
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      mkdir -p $out/share/themes/flexoki
      cp -r . $out/share/themes/flexoki
      runHook postInstall
    '';
  };

  flexokiGtkDir = "${flexoki-gtk}/share/themes/flexoki";

  # Home Manager imports only gtk-4.0/gtk.css (the light variant), which is
  # why GTK4/libadwaita apps such as Nautilus stayed light. GTK 4.20+ maps the
  # GNOME color-scheme preference onto CSS media queries, so copy the named
  # colors from the theme's dark variant under that query. They are appended
  # after the light import and are re-evaluated when flexoki-toggle changes
  # gsettings — no rebuild and no CSS-file rewriting needed.
  flexokiDarkColors = let
    lines = lib.splitString "\n" (builtins.readFile "${flexokiGtkDir}/gtk-4.0/gtk-dark.css");
  in lib.concatMapStringsSep "\n" (line: "  ${line}") (
    lib.filter (lib.hasPrefix "@define-color") lines
  );
in
{
  # Toolkit theming lives here, not in the per-WM module: GTK and Qt apps
  # should look the same in every desktop environment / compositor.

  home.pointerCursor = {
    enable = true;
    name = "Adwaita";
    package = pkgs.adwaita-icon-theme;
    size = 28; # keep in sync with XCURSOR_SIZE in hyprland.lua
    gtk.enable = true;
    x11.enable = true;
  };

  # GTK apps get the official Flexoki theme. The extraConfig keys are carried
  # over verbatim from the hand-written gtk-3.0/gtk-4.0 settings.ini this
  # replaces; the breeze icon/cursor entries in it go away — breeze-icons was
  # never installed, so GTK already fell back to Adwaita (and to a cursor size
  # of 36 instead of the session's 28).
  gtk = {
    enable = true;
    theme = {
      name = "flexoki";
      package = flexoki-gtk;
    };
    # gtk4.theme does not inherit gtk.theme (state-version default) and GTK 4
    # ignores gtk-theme-name anyway — HM uses this to import the theme's
    # gtk-4.0/gtk.css instead.
    gtk4.theme = {
      name = "flexoki";
      package = flexoki-gtk;
    };
    iconTheme = {
      name = "Adwaita";
      package = pkgs.adwaita-icon-theme;
    };
    font = {
      name = theme.font.sans;
      size = theme.font.size.ui;
    };
    # Declared default (dark). The compositor republishes this preference at
    # session start and flexoki-toggle flips it at runtime, so GTK4/
    # libadwaita apps follow the toggle; the settings.ini copy keeps GTK3
    # dark either way, since GTK3 has no runtime path for the preference.
    colorScheme = "dark";
    gtk3.extraConfig = {
      gtk-button-images = "true";
      gtk-decoration-layout = "icon:minimize,maximize,close";
      gtk-enable-animations = "true";
      gtk-menu-images = "true";
      gtk-modules = "colorreload-gtk-module";
      gtk-primary-button-warps-slider = "false";
      gtk-sound-theme-name = "ocean";
      gtk-toolbar-style = "3";
      gtk-xft-dpi = "122880";
    };
    gtk4.extraConfig = {
      gtk-decoration-layout = "icon:minimize,maximize,close";
      gtk-enable-animations = "true";
      gtk-modules = "colorreload-gtk-module";
      gtk-primary-button-warps-slider = "false";
      gtk-sound-theme-name = "ocean";
      gtk-xft-dpi = "122880";
    };
    # The light gtk.css is imported by gtk4.theme above; these overrides make
    # GTK4 follow `prefers-color-scheme: dark` at runtime (Nautilus included).
    gtk4.extraCss = ''
      /* Dark half of the Flexoki GTK4 theme, selected by the desktop
         preference that flexoki-toggle writes to gsettings. */
      @media (prefers-color-scheme: dark) {
${flexokiDarkColors}
      }
    '';
  };

  # Qt apps: qt6ct applies the official Flexoki palette and the same fonts.
  # QT_QPA_PLATFORMTHEME=qt6ct is set in configs/hypr/hyprland.lua; the qt6ct
  # package itself is installed system-wide by environments/hyprland-desktop.nix.
  qt = {
    enable = true;
    # HM's styleNames maps "qtct" to "qt5ct"; naming qt6ct directly keeps
    # QT_QPA_PLATFORMTHEME identical to what hyprland.lua exports.
    platformTheme.name = "qt6ct";
    qt6ctSettings = {
      Appearance = {
        color_scheme_path = "${config.home.homeDirectory}/.config/qt6ct/colors/flexoki-dark.conf";
        custom_palette = true;
        style = "Fusion";
      };
      Fonts = {
        general = "\"${theme.font.sans},${toString theme.font.size.ui}\"";
        fixed = "\"${theme.font.mono},${toString theme.font.size.terminal}\"";
      };
    };
  };

  xdg.configFile."qt6ct/colors/flexoki-dark.conf".source =
    "${flexokiSrc}/qt6ct/flexoki-dark.conf";
}
