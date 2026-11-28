# Intel-only laptop extras. Import alongside `devices/laptop.nix`, not instead
# of it: the generic lid/suspend/NetworkManager/fwupd policy stays there.
{ ... }:
{
  # Intel platforms default to s2idle on some firmware; prefer real S3 where
  # available. Check /sys/power/mem_sleep on the target machine.
  boot.kernelParams = [ "mem_sleep_default=deep" ];

  # thermald is Intel-specific; AMD laptops use the common AMD CPU module from
  # nixos-hardware and power-profiles-daemon instead.
  services.thermald.enable = true;
}
