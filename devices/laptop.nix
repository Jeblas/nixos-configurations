# Vendor-neutral laptop layer. Import this from a host's composition root
# (hosts/<laptop>/default.nix) — never from a desktop machine.
#
# CPU-vendor extras go in sibling files: `laptop-intel.nix` for thermald and
# Intel's S3 sleep default. `modules/services/power.nix` is expected to be in
# the image already (it is imported by modules/nixos/desktop-linux.nix).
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

  # Hibernate / suspend-then-hibernate need a resume device (swap UUID) and an
  # initrd that can find it:
  #   boot.resumeDevice = "/dev/disk/by-uuid/<swap-uuid>";

  # NetworkManager owns wpa_supplicant over D-Bus. Do not import
  # modules/nixos/wireless.nix or set static interfaces.*.useDHCP on this host.
  networking.networkmanager.enable = true;

  # Firmware updates (Wi-Fi/BT firmware, BIOS via fwupd).
  services.fwupd.enable = true;
}
