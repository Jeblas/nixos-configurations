{ config, pkgs, lib, ... }:
let
  theme = import ../theme/flexoki.nix;

  # A Ghostty theme file is another Ghostty config: colors only.
  mkGhosttyTheme = { background, foreground, cursor, cursorText, ansi }: {
    inherit background foreground;
    cursor-color = cursor;
    cursor-text = cursorText;
    palette = lib.imap0 (i: c: "${toString i}=${c}") (ansi.normal ++ ansi.bright);
  };
in
{
  # Applications that support declarative config. Enabling the module both
  # configures the app and puts its package in home.packages, which is why
  # ghostty, mpv and vscode are not listed in
  # home-manager/packages/desktop.nix.

  # Ghostty is the terminal bound in configs/hypr/hyprland.lua. Both Flexoki
  # variants are declared so `theme = light:…,dark:…` can follow the desktop's
  # color-scheme preference — the signal configs/hypr/hyprland.lua pushes with
  # gsettings — without a rebuild.
  programs.ghostty = {
    enable = true;
    # nixpkgs can't build ghostty from source on macOS (that needs xcodebuild
    # and a signed bundle), so the Mac gets the official .dmg repackaged as
    # ghostty-bin — same version, same config, same `ghostty` binary.
    package =
      if pkgs.stdenv.hostPlatform.isDarwin then pkgs.ghostty-bin
      else pkgs.ghostty;
    settings = {
      font-family = theme.font.mono;
      font-size = theme.font.size.terminal;
      background-opacity = 1.0; # fully opaque; no see-through terminal
      theme = "light:flexoki-light,dark:flexoki-dark";
    };
    themes = {
      flexoki-dark = mkGhosttyTheme {
        background = theme.bg;
        foreground = theme.paper;
        cursor = theme.paper;
        cursorText = theme.black;
        ansi = theme.ansi.dark;
      };
      flexoki-light = mkGhosttyTheme {
        background = theme.paper;
        foreground = theme.black;
        cursor = theme.black;
        cursorText = theme.paper;
        ansi = theme.ansi.light;
      };
    };
  };

  programs.mpv = {
    enable = true;
    config = {
      hwdec = "auto-safe";
      vo = "gpu";
      "save-position-on-quit" = true;
    };
  };

  programs.vscode = {
    enable = true;
    mutableExtensionsDir = true;
    profiles.default = {
      # Merge HM settings into the existing file instead of replacing it.
      mutableUserSettings = true;
      extensions = with pkgs.vscode-extensions; [
        bbenoist.nix # Nix language support
        mhutchie.git-graph
        waderyan.gitblame
        # Flexoki color theme (settings/theme/flexoki.nix). Not packaged in
        # nixpkgs either, so fetch it from the marketplace like opencode below.
        (pkgs.vscode-utils.buildVscodeMarketplaceExtension {
          mktplcRef = {
            name = "theme-flexoki";
            publisher = "mthierman";
            version = "0.0.9";
            hash = "sha256-Kc6Ui5Dv/29IodAr5YjqSurUCNnUhzA0TjSGTyUwkzc=";
          };
        })
        # Not packaged in nixpkgs yet, so fetch it from the marketplace.
        (pkgs.vscode-utils.buildVscodeMarketplaceExtension {
          mktplcRef = {
            name = "opencode";
            publisher = "sst-dev";
            version = "1.0.0";
            hash = "sha256-3eyBWrmkpIGzUeHqKXmWaIpEPZrALLIbfZtCPOMV4MQ=";
          };
        })
      ];
      userSettings = {
        # VS Code on Windows/macOS can follow the OS scheme itself. Linux does
        # not implement window.autoDetectColorScheme, so flexoki-toggle writes
        # workbench.colorTheme directly into this mutable settings file (VS Code
        # reloads it live); the initial dark choice is applied at session start
        # by the same script. Leaving colorTheme out of the static settings
        # means a rebuild does not undo a runtime toggle.
        "window.autoDetectColorScheme" = true;
        "workbench.preferredDarkColorTheme" = "Flexoki Dark Blue";
        "workbench.preferredLightColorTheme" = "Flexoki Light Blue";
        "editor.fontFamily" = theme.font.mono;
        "editor.fontSize" = theme.font.size.editor;
        "terminal.integrated.fontFamily" = theme.font.mono;
        "terminal.integrated.fontSize" = theme.font.size.terminal;
        "editor.tabSize" = 2;
        "editor.formatOnSave" = true;
        "files.autoSave" = "afterDelay";
        "git.autofetch" = true;
        "nix.enableLanguageServer" = true;
      };
    };
  };
}
