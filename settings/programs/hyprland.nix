{ config, pkgs, lib, ... }:
let
  # Atlanta, Georgia (33.7490 N, 84.3880 W)
  location = {
    latitude = 33.7490;
    longitude = -84.3880;
  };

  theme = import ../theme/flexoki.nix;

  # One command behind every way into the toggle (keybind, waybar, wofi):
  # flip the GNOME color-scheme preference and reload Hyprland, whose config
  # re-reads it and re-applies borders/shadow (configs/hypr/hyprland.lua).
  # An optional first argument forces a mode instead of toggling.
  flexoki-toggle = pkgs.writeShellScriptBin "flexoki-toggle" ''
    export PATH="${lib.makeBinPath [ pkgs.glib pkgs.hyprland ]}:$PATH"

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

    # Re-run hyprland.lua so apply_theme() picks the new mode up (no-op
    # outside a session, e.g. when called from a launcher during tests).
    hyprctl reload >/dev/null 2>&1 || true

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
          "power-profiles-daemon"
          "cpu"
          "memory"
          "temperature"
          "keyboard-state"
          "custom/theme"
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
      #pulseaudio,
      #tray,
      #idle_inhibitor,
      #privacy,
      #keyboard-state,
      #power-profiles-daemon {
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

  # Night mode / blue-light filter. Manual coordinates avoid needing geoclue.
  services.gammastep = {
    enable = true;
    inherit (location) latitude longitude;
    temperature = {
      day = 6500;
      night = 3500;
    };
    settings.general.adjustment-method = "wayland";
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
