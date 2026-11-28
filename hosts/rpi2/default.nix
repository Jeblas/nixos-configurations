# Raspberry Pi 2 composition root. Hardware support comes from nixos-hardware,
# passed through flake.nix's specialArgs like the other hosts.
{ nixos-hardware, ... }:
{
  imports = [
    nixos-hardware.nixosModules.raspberry-pi-2
  ];
}
