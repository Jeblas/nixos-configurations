# Raspberry Pi 5 composition root.
#
# Boot is direct from the GPU firmware: the FAT partition holds Image, initrd,
# cmdline.txt and config.txt. There is no U-Boot/extlinux stage, which avoids
# the unreliable Pi 5 U-Boot USB/SDIO probe (especially on Rev 1.1 / BCM2712 D0).
{ nixpkgsSrc, nixos-hardware, config, lib, pkgs, ... }:
let
  firmwareBoot = "${pkgs.raspberrypifw}/share/raspberrypi/boot";

  kernelParams = lib.concatStringsSep " " config.boot.kernelParams;
  cmdlineFor = toplevel: "init=${toplevel}/init ${kernelParams}";

  configTxt = pkgs.writeText "config.txt" ''
    arm_64bit=1
    disable_fw_kms_setup=0
    enable_uart=1
    kernel=Image
    initramfs initrd followkernel
  '';
in
{
  imports = [
    "${nixpkgsSrc}/nixos/modules/installer/sd-card/sd-image-aarch64.nix"
    nixos-hardware.nixosModules.raspberry-pi-5
    ./serial-console.nix
  ];

  system.stateVersion = "26.11";
  # Kernel (Image), initrd, dtbs, overlays and GPU firmware all live here.
  sdImage.firmwareSize = 512;

  # Hermes agent web interface on the LAN.
  networking.firewall.allowedTCPPorts = [ 
    9120 # Hermes Agent webapp
  ];

  # rpi-eeprom-update for the Pi 5 EEPROM bootloader.
  environment.systemPackages = [ pkgs.raspberrypi-eeprom ];

  boot.initrd.includeDefaultModules = false;
  # sd-image's all-hardware profile asks for generic aarch64/tpm modules that
  # the Pi kernel does not build; tolerate them instead of failing the initrd.
  boot.initrd.allowMissingModules = true;
  boot.initrd.availableKernelModules = [
    "mmc_block" # includeDefaultModules=false drops the SD block layer
    "sdhci"
  ];

  # The firmware loads Image/initrd directly. The extlinux module stays enabled
  # only because sd-image-aarch64 references its populateCmd at evaluation time;
  # its installer and /boot population are overridden below.
  #
  # Mount the FAT partition at boot so a rebuild can update it.
  fileSystems."/boot/firmware".options = lib.mkForce [ "nofail" ];

  # Nothing needs to be written to /boot on the root filesystem.
  # mkOverride 10: the sd-image definition references extlinux's populateCmd.
  sdImage.populateRootCommands = lib.mkOverride 10 "";

  # mkOverride 10 outranks nixos-hardware's U-Boot firmware staging (mkForce).
  sdImage.populateFirmwareCommands = lib.mkOverride 10 ''
    cp ${firmwareBoot}/bootcode.bin firmware/
    cp ${firmwareBoot}/start*.elf firmware/
    cp ${firmwareBoot}/fixup*.dat firmware/
    cp ${firmwareBoot}/*.dtb firmware/
    cp ${firmwareBoot}/broadcom/*.dtb firmware/ 2>/dev/null || true
    mkdir -p firmware/overlays
    cp ${firmwareBoot}/overlays/* firmware/overlays/

    install -m 0644 ${config.system.build.toplevel}/kernel firmware/Image
    install -m 0644 ${config.system.build.toplevel}/initrd firmware/initrd
    printf '%s\n' '${cmdlineFor "${config.system.build.toplevel}"}' > firmware/cmdline.txt
    cp ${configTxt} firmware/config.txt
  '';

  # switch-to-configuration passes the new toplevel as $1. Update the FAT
  # atomically so an interrupted switch cannot leave a half-written kernel.
  system.build.installBootLoader = lib.mkForce (
    pkgs.writeShellScript "install-rpi5-direct-boot" ''
      set -euo pipefail
      toplevel="$1"
      fw=/boot/firmware
      ${pkgs.coreutils}/bin/mkdir -p "$fw"
      if ! ${pkgs.util-linux}/bin/mountpoint -q "$fw"; then
        ${pkgs.util-linux}/bin/mount "$fw"
      fi
      ${pkgs.coreutils}/bin/install -m 0644 "$toplevel/kernel" "$fw/Image.new"
      ${pkgs.coreutils}/bin/install -m 0644 "$toplevel/initrd" "$fw/initrd.new"
      printf '%s\n' "init=$toplevel/init ${kernelParams}" > "$fw/cmdline.txt.new"
      ${pkgs.coreutils}/bin/install -m 0644 ${configTxt} "$fw/config.txt.new"
      ${pkgs.coreutils}/bin/sync
      ${pkgs.coreutils}/bin/mv "$fw/Image.new" "$fw/Image"
      ${pkgs.coreutils}/bin/mv "$fw/initrd.new" "$fw/initrd"
      ${pkgs.coreutils}/bin/mv "$fw/cmdline.txt.new" "$fw/cmdline.txt"
      ${pkgs.coreutils}/bin/mv "$fw/config.txt.new" "$fw/config.txt"
    ''
  );
}
