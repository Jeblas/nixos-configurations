# Shared power baseline for desktop and laptop images.
#
# logind, udev and D-Bus are already handled by NixOS; these are the two
# user-visible power daemons that need an explicit opt-in:
#   - upower exposes battery/AC state to applets (Waybar's battery module, ...)
#   - power-profiles-daemon provides balanced/performance/power-saver via D-Bus
#     (Waybar already has a power-profiles-daemon module).
#
# Pick ONE governor backend per host: power-profiles-daemon, tlp, auto-cpufreq
# or tuned. NixOS asserts if more than one is enabled.
{ ... }:
{
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;
}
