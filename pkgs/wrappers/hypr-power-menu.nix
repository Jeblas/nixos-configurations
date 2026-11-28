{ pkgs, lib, ... }:

pkgs.writeShellScriptBin "hypr-power-menu" ''
  export PATH="${lib.makeBinPath [ pkgs.wofi pkgs.systemd pkgs.hyprland ]}:$PATH"

  choice="$(printf 'Lock\nSuspend\nHibernate\nReboot\nShutdown\n' \
    | wofi --dmenu --prompt 'Power')" || exit 0

  case "$choice" in
    Lock)     hyprlock ;;
    Suspend)  systemctl suspend ;;
    Hibernate) systemctl hibernate ;;
    Reboot)   systemctl reboot ;;
    Shutdown) systemctl poweroff ;;
  esac
''
