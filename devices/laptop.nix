# Laptop hardware/session layer. Import this from a machine's composition root
# (machines/<laptop>/default.nix) — never from a desktop machine.
#
# `settings/services/power.nix` is expected to be in the image already (it is
# imported by environments/desktop-linux.nix).
{ ... }:
{
  # Closing the lid suspends, also when plugged in. On a laptop that lives in a
  # dock, set HandleLidSwitchDocked = "ignore" instead.
  # NOTE: the old services.logind.lidSwitch / extraConfig options were renamed;
  # current nixpkgs uses services.logind.settings.Login.*.
  services.logind.settings.Login = {
    HandleLidSwitch = "suspend";
    HandleLidSwitchExternalPower = "suspend";
    HandlePowerKey = "suspend";
    SuspendState = "mem";
  };

  # Intel platforms default to s2idle on some firmware; prefer real S3 where
  # available. Check /sys/power/mem_sleep on the target machine.
  boot.kernelParams = [ "mem_sleep_default=deep" ];

  # Hibernate / suspend-then-hibernate need a resume device (swap UUID) and an
  # initrd that can find it:
  #   boot.resumeDevice = "/dev/disk/by-uuid/<swap-uuid>";

  # NetworkManager owns wpa_supplicant over D-Bus. Do not import
  # settings/wireless.nix or set static interfaces.*.useDHCP on this host.
  networking.networkmanager.enable = true;

  # thermald is Intel-specific; drop it on AMD laptops.
  services.thermald.enable = true;

  # Firmware updates (Wi-Fi/BT firmware, BIOS via fwupd).
  services.fwupd.enable = true;
}
