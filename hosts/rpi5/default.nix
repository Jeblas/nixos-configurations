# Raspberry Pi 5 composition root: image type, hardware modules and the
# serial-console tweak all belong to the host, not to flake.nix.
{ nixpkgsSrc, nixos-hardware, ... }:
{
  imports = [
    "${nixpkgsSrc}/nixos/modules/installer/sd-card/sd-image-aarch64.nix"
    nixos-hardware.nixosModules.raspberry-pi-5
    ./serial-console.nix
  ];

  system.stateVersion = "26.11";
  sdImage.compressImage = true;
  boot.initrd.includeDefaultModules = false;

  # Ensure you still have the essentials to boot and see the screen.
  boot.initrd.availableKernelModules = [
    "vc4"
    "pcie_brcmstb" # critical for RPi5 PCIe/USB
    "reset_raspberrypi"
  ];
}
