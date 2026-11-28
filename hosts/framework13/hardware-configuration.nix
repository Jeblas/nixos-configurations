# LUKS2 + btrfs scaffold for the Framework 13. Replace both UUID placeholders
# with the values from `blkid` during the first install; see docs/framework13.md.
# The ESP (/boot) stays unencrypted; root, /home and /var live in the mapper.
{ ... }:
{
  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "thunderbolt"
    "usb_storage"
    "usbhid"
    "sd_mod"
    "sr_mod"
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # UUID of the encrypted partition, not of the btrfs filesystem inside it.
  boot.initrd.luks.devices.cryptroot.device =
    "/dev/disk/by-uuid/REPLACE-WITH-LUKS-UUID";

  fileSystems."/" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [
      "subvol=@"
      "compress=zstd:1"
      "space_cache=v2"
      "ssd"
      "noatime"
    ];
  };

  fileSystems."/home" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [
      "subvol=@home"
      "compress=zstd:1"
      "space_cache=v2"
      "ssd"
      "noatime"
    ];
  };

  fileSystems."/var" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [
      "subvol=@var"
      "compress=zstd:1"
      "space_cache=v2"
      "ssd"
      "noatime"
    ];
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/REPLACE-WITH-EFI-UUID";
    fsType = "vfat";
    options = [
      "fmask=0022"
      "dmask=0022"
    ];
  };
}
