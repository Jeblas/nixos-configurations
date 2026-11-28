{ pkgs, lib, homeDirectory, ... }:
let
  vscodeSettings = "${homeDirectory}/.config/Code/User/settings.json";
in
pkgs.writeShellScriptBin "flexoki-toggle" ''
  export PATH="${lib.makeBinPath [ pkgs.glib pkgs.hyprland pkgs.jq pkgs.coreutils ]}:$PATH"

  schema=org.gnome.desktop.interface
  case "''${1:-}" in
    dark)  next=prefer-dark ;;
    light) next=prefer-light ;;
    *)
      current="$(gsettings get "$schema" color-scheme)"
      if [ "$current" = "'prefer-light'" ]; then
        next=prefer-dark
      else
        next=prefer-light
      fi
      ;;
  esac

  gsettings set "$schema" color-scheme "$next"

  # VS Code on Linux does not implement window.autoDetectColorScheme, so
  # mirror the preference into its mutable settings.json. VS Code watches
  # that file and applies the theme in already-open windows.
  vscode_theme="Flexoki Dark Blue"
  if [ "$next" = "prefer-light" ]; then
    vscode_theme="Flexoki Light Blue"
  fi
  if [ -f "${vscodeSettings}" ]; then
    tmp="$(mktemp "${vscodeSettings}.XXXXXX")"
    if jq --arg theme "$vscode_theme" \
        '."workbench.colorTheme" = $theme' "${vscodeSettings}" > "$tmp"; then
      mv "$tmp" "${vscodeSettings}"
    else
      rm -f "$tmp"
    fi
  fi

  # Re-run the Hyprland config modules so apply_theme() picks the new mode up (no-op
  # outside a session, e.g. when called from a launcher during tests).
  if [ "''${2:-}" != "--no-reload" ]; then
    hyprctl reload >/dev/null 2>&1 || true
  fi

  # NOTE: do not signal waybar from here to refresh its icon. A bar started
  # before a config that declares `signal` has no handler for that realtime
  # signal, whose default action is to kill the process — that is exactly
  # how the bar disappeared once already. The module just polls instead.
''
