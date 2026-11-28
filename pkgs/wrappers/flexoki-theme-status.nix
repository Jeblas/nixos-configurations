{ pkgs, lib, ... }:

pkgs.writeShellScriptBin "flexoki-theme-status" ''
  export PATH="${lib.makeBinPath [ pkgs.glib ]}:$PATH"

  current="$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null || true)"
  if [ "$current" = "'prefer-light'" ]; then
    echo '{"text": "☀️", "tooltip": "Flexoki light — click for dark"}'
  else
    echo '{"text": "🌙", "tooltip": "Flexoki dark — click for light"}'
  fi
''
