{ config, pkgs, lib, ... }:
let
  theme = import ../theme/flexoki.nix;

  # hyprlock wants rgba(rrggbbaa), while the palette stores #rrggbb.
  hyprColor = color: alpha: "rgba(${builtins.substring 1 6 color}${alpha})";

  # VS Code's mutable user settings. programs.vscode writes this file on
  # activation; jq edits below survive rebuilds (HM merges static settings on
  # top, and workbench.colorTheme is deliberately not declared statically).
  vscodeSettings = "${config.home.homeDirectory}/.config/Code/User/settings.json";

  # One command behind every way into the toggle (keybind, waybar, wofi):
  # flip the GNOME color-scheme preference and reload Hyprland, whose config
  # re-reads it and re-applies borders/shadow (configs/hypr/hyprland.lua).
  # An optional first argument forces a mode instead of toggling; a second
  # argument of --no-reload is used by the session-start hook.
  flexoki-toggle = pkgs.writeShellScriptBin "flexoki-toggle" ''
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

    # Re-run hyprland.lua so apply_theme() picks the new mode up (no-op
    # outside a session, e.g. when called from a launcher during tests).
    if [ "''${2:-}" != "--no-reload" ]; then
      hyprctl reload >/dev/null 2>&1 || true
    fi

    # NOTE: do not signal waybar from here to refresh its icon. A bar started
    # before a config that declares `signal` has no handler for that realtime
    # signal, whose default action is to kill the process — that is exactly
    # how the bar disappeared once already. The module just polls instead.
  '';

  # What the waybar custom/theme module shows: current mode + a hint label.
  flexoki-theme-status = pkgs.writeShellScriptBin "flexoki-theme-status" ''
    export PATH="${lib.makeBinPath [ pkgs.glib ]}:$PATH"

    current="$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null || true)"
    if [ "$current" = "'prefer-light'" ]; then
      echo '{"text": "☀️", "tooltip": "Flexoki light — click for dark"}'
    else
      echo '{"text": "🌙", "tooltip": "Flexoki dark — click for light"}'
    fi
  '';

  # Power menu behind the Waybar `custom/power` button. Uses the same wofi
  # dmenu as the launcher; systemctl needs systemd, hyprlock needs hyprland.
  powerMenu = pkgs.writeShellScriptBin "hypr-power-menu" ''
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
  '';

  # Screenshots and the snipping overlay. grimblast glues together grim,
  # slurp, hyprpicker and wl-copy: `--freeze` holds the image still while you
  # drag (or click a window to snap it), and `copysave` puts the PNG on the
  # clipboard *and* in ~/Pictures/Screenshots. mako shows the notification.
  # SLURP_ARGS keeps the selection UI on the Flexoki palette.
  screenshot = pkgs.writeShellScriptBin "hypr-screenshot" ''
    export PATH="${lib.makeBinPath [ pkgs.grimblast pkgs.coreutils ]}:$PATH"
    export XDG_SCREENSHOTS_DIR="${config.home.homeDirectory}/Pictures/Screenshots"
    mkdir -p "$XDG_SCREENSHOTS_DIR"

    # slurp: dim the screen, cyan fill, blue border, live dimensions.
    export SLURP_ARGS="-d -b ${theme.black}cc -s ${theme.cyan."400"}22 -c ${theme.blue."400"} -w 2"

    target="''${1:-area}"
    case "$target" in
      area | screen | output | active) ;;
      *)
        echo "usage: hypr-screenshot [area|screen|output|active]" >&2
        exit 2
        ;;
    esac

    # Only the snipping overlay needs a frozen frame; the fixed targets would
    # otherwise capture hyprpicker's own overlay.
    if [ "$target" = area ]; then
      exec grimblast --notify --freeze copysave area
    fi
    exec grimblast --notify copysave "$target"
  '';
in
{
  # Applications from environments/hyprland-desktop.nix that support
  # declarative config. The compositor itself is still started system-wide.

  # Regular/standard pointer for the Hyprland session: the Adwaita arrow
  # (pairs with XCURSOR_THEME in hyprland.lua), for GTK apps and X11 clients.


  # Lets any launcher — including wofi's drun — toggle the theme.
  xdg.desktopEntries.flexoki-theme = {
    name = "Toggle light/dark theme";
    genericName = "Color scheme";
    comment = "Switch between the Flexoki dark and light schemes";
    exec = "${flexoki-toggle}/bin/flexoki-toggle";
    icon = "preferences-desktop-color";
    terminal = false;
    categories = [ "Settings" "DesktopSettings" ];
  };

  home.packages = [
    flexoki-toggle
    flexoki-theme-status
    powerMenu
    screenshot
    pkgs.grimblast # grim + slurp + wl-copy, wrapped by hypr-screenshot
    pkgs.libnotify # notify-send, used by the battery module's low-battery events
  ];


  # TODO use tofi probably fullscreen config or quickshell
  programs.wofi = {
    enable = true;
    settings = {
      show = "drun";
      prompt = "Search";
      width = 600;
      height = 400;
      location = "center";
      allow_images = false;
      insensitive = true;
    };
    style = ''
      * {
        font-family: ${theme.font.css};
        font-size: ${toString theme.font.size.menu}px;
      }

      window {
        background-color: ${theme.bg2};
        color: ${theme.tx};
        border: 2px solid ${theme.blue."400"};
        border-radius: 8px;
      }

      #input {
        margin: 8px;
        padding: 8px;
        border: none;
        border-radius: 4px;
        background-color: ${theme.ui2};
        color: ${theme.tx};
      }

      #entry {
        padding: 6px;
      }

      #entry:selected {
        background-color: ${theme.blue."400"};
        color: ${theme.black};
      }
    '';
  };

  programs.waybar = {
    enable = true;
    settings = [
      {
        layer = "top";
        position = "bottom";
        height = 30;
        spacing = 8;
        modules-left = [
          "hyprland/workspaces"
          "hyprland/mode"
          "hyprland/scratchpad"
        ];
        modules-center = [ "hyprland/window" ];
        modules-right = [
          "privacy"
          "idle_inhibitor"
          "pulseaudio"
          "network"
          "bluetooth"
          "cpu"
          "memory"
          "temperature"
          "battery"
          "power-profiles-daemon"
          "keyboard-state"
          "custom/theme"
          "custom/power"
          "clock"
          "tray"
        ];

        "custom/theme" = {
          exec = "${flexoki-theme-status}/bin/flexoki-theme-status";
          return-type = "json";
          format = "{}";
          tooltip = true;
          # Poll instead of using waybar's `signal`: signalling kills bars
          # started before the config that declares the signal (see the note
          # in flexoki-toggle).
          interval = 10;
          on-click = "${flexoki-toggle}/bin/flexoki-toggle";
        };

        "custom/power" = {
          format = "⏻";
          tooltip-format = "Power: lock / suspend / hibernate / reboot / shutdown";
          on-click = "${powerMenu}/bin/hypr-power-menu";
        };

        # Waybar hides this module entirely when there is no battery, so it is
        # safe to keep in the shared config for desktop hosts too.
        "battery" = {
          states = {
            warning = 30;
            critical = 15;
          };
          interval = 30;
          format = "{capacity}% {icon}";
          format-charging = "{capacity}% ";
          format-full = "";
          format-icons = [ "" "" "" "" "" ];
          tooltip-format = "{timeTo} · {power} W\nHealth: {health}% · {cycles} cycles";
          events = {
            "on-discharging-warning" = "${pkgs.libnotify}/bin/notify-send -u normal 'Battery low'";
            "on-discharging-critical" = "${pkgs.libnotify}/bin/notify-send -u critical 'Battery critical'";
          };
        };

        # bluetoothd is always on (devices/bluetooth.nix); the module tracks
        # connections and opens blueman-manager on click for pairing.
        "bluetooth" = {
          format = " {status}";
          format-off = "";
          format-on = "";
          format-connected = " {num_connections}";
          format-disabled = "";
          format-no-controller = "";
          tooltip-format = "{controller_alias} ({controller_address})";
          tooltip-format-connected = "{controller_alias}\n{device_enumerate}";
          tooltip-format-enumerate-connected = "{device_alias}";
          on-click = "${pkgs.blueman}/bin/blueman-manager";
        };

        "hyprland/mode" = {
          format = "<span style=\"italic\">{}</span>";
        };

        "hyprland/scratchpad" = {
          format = "{icon} {count}";
          show-empty = false;
          format-icons = [ "" "" ];
          tooltip = true;
          tooltip-format = "{app}: {title}";
        };

        "idle_inhibitor" = {
          format = "{icon}";
          format-icons = {
            activated = "";
            deactivated = "";
          };
        };

        "tray" = {
          spacing = 10;
        };

        "clock" = {
          tooltip-format = "<big>{:%Y %B}</big>\n<tt><small>{calendar}</small></tt>";
          format-alt = "{:%Y-%m-%d}";
        };

        "cpu" = {
          format = "{max_frequency}GHz {usage}% ";
          tooltip = false;
        };

        "memory" = {
          format = "{}% ";
        };

        "temperature" = {
          critical-threshold = 80;
          format = "{temperatureC}°C {icon}";
          format-icons = [ "" "" "" ];
        };

        "power-profiles-daemon" = {
          format = "{icon}";
          tooltip = true;
          tooltip-format = "Power profile: {profile}\nDriver: {driver}";
          format-icons = {
            default = "";
            performance = "";
            balanced = "";
            power-saver = "";
          };
        };

        "privacy" = {
          icon-spacing = 4;
          icon-size = 18;
          transition-duration = 250;
          modules = [
            {
              type = "screenshare";
              tooltip = true;
              tooltip-icon-size = 24;
            }
            {
              type = "audio-out";
              tooltip = true;
              tooltip-icon-size = 24;
            }
            {
              type = "audio-in";
              tooltip = true;
              tooltip-icon-size = 24;
            }
          ];
        };

        "network" = {
          format-wifi = "{essid} ({signalStrength}%) ";
          format-ethernet = "{ipaddr}/{cidr}";
          format-linked = "{ifname} (No IP)";
          format-disconnected = "Disconnected ⚠";
          format-alt = "{ifname}: {ipaddr}/{cidr}";
          tooltip-format = "{ifname} via {gwaddr}";
        };

        "pulseaudio" = {
          format = "{volume}% {icon} {format_source}";
          format-bluetooth = "{volume}% {icon} {format_source}";
          format-bluetooth-muted = " {icon} {format_source}";
          format-muted = " {format_source}";
          format-source = "{volume}% ";
          format-source-muted = "";
          on-click = "pavucontrol";
          format-icons = {
            headphone = "";
            hands-free = "";
            headset = "";
            phone = "";
            portable = "";
            car = "";
            default = [ "" "" "" ];
          };
        };

        "keyboard-state" = {
          numlock = true;
          capslock = true;
          format = "{icon}";
          format-icons = {
            locked = "";
            unlocked = "";
          };
        };
      }
    ];
    style = ''
      * {
        border: none;
        border-radius: 0;
        font-family: ${theme.font.css};
        font-size: ${toString theme.font.size.bar}px;
        min-height: 0;
      }

      window#waybar {
        background-color: ${theme.ui};
        color: ${theme.tx};
      }

      #workspaces button {
        padding: 0 6px;
        color: ${theme.tx};
      }

      #workspaces button.active {
        background-color: ${theme.blue."400"};
        color: ${theme.black};
      }

      #clock,
      #cpu,
      #memory,
      #temperature,
      #network,
      #bluetooth,
      #battery,
      #pulseaudio,
      #tray,
      #idle_inhibitor,
      #privacy,
      #keyboard-state,
      #power-profiles-daemon,
      #custom-power {
        padding: 0 8px;
      }

      #battery.warning {
        color: ${theme.orange."400"};
      }

      #battery.critical {
        color: ${theme.red."400"};
      }
    '';
  };

  services.mako = {
    enable = true;
    settings = {
      anchor = "top-right";
      background-color = theme.bg2;
      text-color = theme.tx;
      border-color = theme.blue."400";
      border-radius = 8;
      border-size = 2;
      default-timeout = 5000;
      font = "${theme.font.mono} ${toString theme.font.size.notify}";
      icons = true;
      markup = true;
      padding = "8";
      margin = "8";
    };
  };

  # Lock screen. Home Manager installs the binary and writes hyprlock.conf;
  # environments/hyprland-desktop.nix registers the matching NixOS PAM service,
  # without which the password can never be checked.
  programs.hyprlock = {
    enable = true;
    settings = {
      general = {
        hide_cursor = true;
        ignore_empty_input = true;
      };
      background = [
        {
          monitor = "";
          path = "screenshot";
          blur_passes = 3;
          blur_size = 8;
        }
      ];
      input-field = [
        {
          monitor = "";
          size = "300, 60";
          position = "0, -80";
          outline_thickness = 3;
          inner_color = hyprColor theme.bg2 "cc";
          outer_color = hyprColor theme.blue."400" "ff";
          font_color = hyprColor theme.tx "ff";
          check_color = hyprColor theme.yellow."400" "ff";
          fail_color = hyprColor theme.red."400" "ff";
          font_family = theme.font.mono;
          placeholder_text = "Password...";
          fade_on_empty = false;
          rounding = 8;
        }
      ];
      label = [
        {
          monitor = "";
          text = "$TIME";
          color = hyprColor theme.tx "ff";
          font_size = 48;
          font_family = theme.font.mono;
          position = "0, -180";
          halign = "center";
          valign = "center";
        }
      ];
    };
  };

  # Idle handling: lock after 5 minutes, blank the outputs 30 seconds later.
  # The guard keeps a second lock screen from appearing when SUPER+L already
  # locked the session. Hyprland 0.57 uses Lua dispatch syntax via hyprctl.
  services.hypridle = {
    enable = true;
    settings = {
      general = {
        lock_cmd = "pgrep -x hyprlock >/dev/null || hyprlock";
        after_sleep_cmd = "hyprctl dispatch 'hl.dsp.dpms({action = \"on\"})'";
      };
      listener = [
        {
          timeout = 300;
          on-timeout = "pgrep -x hyprlock >/dev/null || hyprlock";
        }
        {
          timeout = 330;
          on-timeout = "hyprctl dispatch 'hl.dsp.dpms({action = \"off\"})'";
          on-resume = "hyprctl dispatch 'hl.dsp.dpms({action = \"on\"})'";
        }
      ];
    };
  };

  # Night light, native to Hyprland. Fixed profiles replace gammastep's
  # location-based sunrise/sunset, so no geoclue or manual coordinates remain.
  services.hyprsunset = {
    enable = true;
    settings = {
      profile = [
        {
          time = "07:30";
          temperature = 6500;
        }
        {
          time = "21:00";
          temperature = 3500;
        }
      ];
    };
  };

  # The compositor's own config: linked from the repo instead of written out
  # by Home Manager, so ~/.config/hypr/hyprland.lua is a symlink into the
  # flake's store path. Edit configs/hypr/hyprland.lua and rebuild to apply.
  # Hyprland loads it at startup and on `hyprctl reload`.
  xdg.configFile."hypr/hyprland.lua".source =
    ../../configs/hypr/hyprland.lua;

  # The compositor already starts hyprpaper from hyprland.lua, so only manage
  # its config here instead of enabling a second systemd instance.
  xdg.configFile."hypr/hyprpaper.conf".text = lib.hm.generators.toHyprconf {
    attrs = {
      splash = false;
      ipc = "on";
      wallpaper = [
        {
          monitor = "DP-1";
          path = "${config.home.homeDirectory}/Pictures/Wallpapers/Mountain.png";
          fit_mode = "cover";
        }
        {
          monitor = "DP-2";
          path = "${config.home.homeDirectory}/Pictures/Wallpapers/Mountain.png";
          fit_mode = "cover";
        }
      ];
    };
    importantPrefixes = [ "$" "monitor" ];
  };
}
