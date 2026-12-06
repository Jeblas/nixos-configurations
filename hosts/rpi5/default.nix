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

  # sd-image-aarch64.nix pulls in profiles/all-hardware.nix, which asks the
  # initrd for generic aarch64 drivers (Rockchip/Allwinner dw-hdmi,
  # rockchipdrm, sun4i-drm, ...) and tpm-crb. The Raspberry Pi vendor kernel
  # does not build those, and makeModulesClosure aborts on the first missing
  # module. Tolerate them; the modules this board actually needs are listed
  # below and come from nixos-hardware's Pi 5 module.
  boot.initrd.allowMissingModules = true;

  # Ensure you still have the essentials to boot and see the screen.
  boot.initrd.availableKernelModules = [
    "vc4"
    "pcie_brcmstb" # critical for RPi5 PCIe/USB
    "reset_raspberrypi"
  ];
}
