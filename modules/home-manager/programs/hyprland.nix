{ config, pkgs, lib, ... }:
let
  theme = import ../../../lib/theme.nix;

  # config-bound shell wrappers now live in pkgs/wrappers/, following the same
  # callPackage layout as the application folders in pkgs/.
  wrappers = import ../../../pkgs/wrappers {
    inherit pkgs lib config theme;
  };

  # hyprlock wants rgba(rrggbbaa), while the palette stores #rrggbb.
  hyprColor = color: alpha: "rgba(${builtins.substring 1 6 color}${alpha})";

in
{
  # Applications from modules/nixos/desktop-hyprland.nix that support
  # declarative config. The compositor itself is still started system-wide.

  # Regular/standard pointer for the Hyprland session: the Adwaita arrow
  # (pairs with XCURSOR_SIZE in configs/hypr/modules/appearance.lua), for GTK
  # apps and X11 clients.


  # Lets any launcher — including wofi's drun — toggle the theme.
  xdg.desktopEntries.flexoki-theme = {
    name = "Toggle light/dark theme";
    genericName = "Color scheme";
    comment = "Switch between the Flexoki dark and light schemes";
    exec = "${wrappers.flexoki-toggle}/bin/flexoki-toggle";
    icon = "preferences-desktop-color";
    terminal = false;
    categories = [ "Settings" "DesktopSettings" ];
  };

  home.packages = [
    wrappers.flexoki-toggle
    wrappers.flexoki-theme-status
    wrappers.hypr-power-menu
    wrappers.hypr-screenshot
    pkgs.grimblast # grim + slurp + wl-copy, wrapped by hypr-screenshot
    pkgs.impala # iwd Wi-Fi TUI launched by the Waybar custom/wireless button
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
          "custom/wireless"
          "bluetooth"
          "cpu"
          "memory"
          "temperature"
          "battery"
          "power-profiles-daemon"
          "keyboard-state"
          "custom/removable"
          "custom/theme"
          "custom/power"
          "clock"
          "tray"
        ];

        "custom/theme" = {
          exec = "${wrappers.flexoki-theme-status}/bin/flexoki-theme-status";
          return-type = "json";
          format = "{}";
          tooltip = true;
          # Poll instead of using waybar's `signal`: signalling kills bars
          # started before the config that declares the signal (see the note
          # in flexoki-toggle).
          interval = 10;
          on-click = "${wrappers.flexoki-toggle}/bin/flexoki-toggle";
        };

        "custom/power" = {
          format = "⏻";
          tooltip-format = "Power: lock / suspend / hibernate / reboot / shutdown";
          on-click = "${wrappers.hypr-power-menu}/bin/hypr-power-menu";
        };

        # Impala is a TUI for iwd; launch it in a terminal from the bar.
        "custom/wireless" = {
          format = "";
          tooltip-format = "Wireless settings (impala)";
          on-click = "${pkgs.ghostty}/bin/ghostty -e ${pkgs.impala}/bin/impala";
        };

        # Removable media. udiskie (services.udiskie) mounts on insert; this
        # button only covers what it leaves behind — a filesystem it refused —
        # and unmounting without a terminal. The script prints nothing when no
        # removable filesystem is attached, and waybar hides the module then.
        "custom/removable" = {
          exec = "${wrappers.disk-menu}/bin/disk-menu status";
          return-type = "json";
          format = "{}";
          hide-empty-text = true;
          tooltip = true;
          interval = 5;
          on-click = "${wrappers.disk-menu}/bin/disk-menu menu";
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
      #custom-wireless,
      #custom-removable,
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

      /* A removable filesystem that is not mounted wants attention; a mounted
         one looks like any other icon in the bar. */
      #custom-removable.unmounted {
        color: ${theme.orange."400"};
      }

      #battery.warning {
        color: ${theme.orange."400"};
      }

      #battery.critical {
        color: ${theme.red."400"};
      }
    '';
  };

  # Removable media. udisksd only exposes mount/unmount over D-Bus, so a
  # session daemon has to act on insert; this is the one that does. The unit
  # is WantedBy=graphical-session.target, which Hyprland brings up through
  # start-hyprland — no exec-once needed. tray = "never": the bar has
  # custom/removable, and udiskie's tray wants tray.target otherwise.
  services.udiskie = {
    enable = true;
    automount = true;
    notify = true;
    tray = "never";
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
  # modules/nixos/desktop-hyprland.nix registers the matching NixOS PAM service,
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
          time = "18:00";
          temperature = 3500;
        }
      ];
    };
  };

  # The compositor's own config: linked from the repo instead of written out
  # by Home Manager, so ~/.config/hypr/hyprland.lua (and every module it
  # requires) is a symlink into the flake's store path. hyprland.lua is only
  # the entry point; the real config lives in configs/hypr/modules/. Edit the
  # relevant module there and rebuild to apply. Hyprland loads the entry point
  # at startup and on `hyprctl reload`, and watches the required modules.
  xdg.configFile."hypr/hyprland.lua".source =
    ../../../configs/hypr/hyprland.lua;
  xdg.configFile."hypr/modules/theme.lua".source =
    ../../../configs/hypr/modules/theme.lua;
  xdg.configFile."hypr/modules/programs.lua".source =
    ../../../configs/hypr/modules/programs.lua;
  xdg.configFile."hypr/modules/monitors.lua".source =
    ../../../configs/hypr/modules/monitors.lua;
  xdg.configFile."hypr/modules/appearance.lua".source =
    ../../../configs/hypr/modules/appearance.lua;
  xdg.configFile."hypr/modules/input.lua".source =
    ../../../configs/hypr/modules/input.lua;
  xdg.configFile."hypr/modules/autostart.lua".source =
    ../../../configs/hypr/modules/autostart.lua;
  xdg.configFile."hypr/modules/binds.lua".source =
    ../../../configs/hypr/modules/binds.lua;
  xdg.configFile."hypr/modules/rules.lua".source =
    ../../../configs/hypr/modules/rules.lua;

  # The compositor already starts hyprpaper from the autostart module, so only manage
  # its config here instead of enabling a second systemd instance.
  xdg.configFile."hypr/hyprpaper.conf".text = lib.hm.generators.toHyprconf {
    attrs = {
      splash = false;
      ipc = "on";
      wallpaper = [
        {
          # Empty monitor is hyprpaper's fallback: it applies to every output,
          # including a TV/HDMI port that is not named here. One image for all
          # monitors, without hardcoding DP-1/DP-2.
          monitor = "";
          path = "${config.home.homeDirectory}/Pictures/Wallpapers/Mountain.png";
          fit_mode = "cover";
        }
      ];
    };
    importantPrefixes = [ "$" "monitor" ];
  };
}
