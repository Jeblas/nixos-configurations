# Framework Laptop 13 with AMD Ryzen AI 300 series.
#
# nixos-hardware owns the CPU/GPU, firmware, audio and suspend quirks; the
# vendor-neutral laptop layer adds the logind lid policy, NetworkManager and
# fwupd. The desktop image supplies power-profiles-daemon through
# modules/services/power.nix.
{ nixos-hardware, ... }:
{
  imports = [
    nixos-hardware.nixosModules.framework-amd-ai-300-series
    ./hardware-configuration.nix
    ../../devices/bluetooth.nix
    ../../devices/laptop.nix
  ];

  system.stateVersion = "26.11";
}
