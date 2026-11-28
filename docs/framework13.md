# First-time setup: Framework Laptop 13 (AMD Ryzen AI 300)

This guide installs the `framework13` configuration from this repo on a
Framework Laptop 13 with an AMD Ryzen AI 300-series processor, using **LUKS2
full-disk encryption** for the root filesystem. The EFI System Partition stays
unencrypted, as required by firmware.

The repo config already handles the model-specific bits through
`nixos-hardware.nixosModules.framework-amd-ai-300-series` (AMD CPU/GPU,
firmware, audio quirks, fingerprint, suspend workaround) and
`devices/laptop.nix` (lid policy, NetworkManager, fwupd). Do **not** import
`devices/laptop-intel.nix`; thermald and `mem_sleep_default=deep` are Intel-only.

---

## 0. Before you start

- Back up anything on the laptop. The steps below erase the NVMe drive.
- Use a recent NixOS live USB. The Framework module expects Linux ≥ 6.15 for
  reliable suspend; this repo's nixpkgs currently provides 6.18.x, and the
  module bumps to `linuxPackages_latest` when the kernel is older.
- Leave **Secure Boot disabled** for the first install unless you already have
  a key-signing setup for the NixOS kernel and initrd.
- Keep the USB stick nearby after install: firmware updates can occasionally
  need recovery.

---

## 1. Boot the live USB and connect to the network

Boot the NixOS ISO, then connect to Wi-Fi:

```sh
nmcli dev wifi connect "YOUR_SSID" --ask
```

Check that you have an address:

```sh
ip a
ping -c 1 nixos.org
```

If your laptop uses a USB-C Ethernet adapter instead, NetworkManager should
already have a wired connection; verify with `nmcli device status`.

---

## 2. Identify the target disk

```sh
lsblk -d -o NAME,SIZE,MODEL
lsblk -f
```

These commands assume the NVMe drive is `/dev/nvme0n1`. Verify that before
continuing. The target layout will be:

| Partition | Size | Type | Contents |
|-----------|------|------|----------|
| `/dev/nvme0n1p1` | 1 GiB | EFI (ef00) | FAT32, unencrypted, mounted at `/boot` |
| `/dev/nvme0n1p2` | rest | Linux (8300) | LUKS2 container named `cryptroot` |

Inside the LUKS container is a btrfs filesystem with subvolumes `@`, `@home`
and `@var`.

---

## 3. Partition and encrypt

> **Destructive:** replace `/dev/nvme0n1` with the real disk from step 2.

```sh
disk=/dev/nvme0n1

wipefs -a "$disk"
sgdisk --zap-all "$disk"

sgdisk -n 1:0:+1G -t 1:ef00 -c 1:"EFI" "$disk"
sgdisk -n 2:0:0 -t 2:8300 -c 2:"LUKS" "$disk"

mkfs.fat -F32 "${disk}p1"
```

Create the LUKS2 container and open it. Pick a passphrase you can type at every
boot; this setup does not unlock via TPM.

```sh
cryptsetup luksFormat --type luks2 "${disk}p2"
cryptsetup open "${disk}p2" cryptroot
```

Create btrfs and the subvolumes:

```sh
mkfs.btrfs -L cryptroot /dev/mapper/cryptroot

mount -t btrfs -o compress=zstd:1 /dev/mapper/cryptroot /mnt
btrfs subvolume create /mnt/@
btrfs subvolume create /mnt/@home
btrfs subvolume create /mnt/@var
umount /mnt
```

Mount the install target:

```sh
mount -o subvol=@,compress=zstd:1,space_cache=v2,ssd,noatime /dev/mapper/cryptroot /mnt
mkdir -p /mnt/boot /mnt/home /mnt/var

mount "${disk}p1" /mnt/boot
mount -o subvol=@home,compress=zstd:1,space_cache=v2,ssd,noatime /dev/mapper/cryptroot /mnt/home
mount -o subvol=@var,compress=zstd:1,space_cache=v2,ssd,noatime /dev/mapper/cryptroot /mnt/var
```

Confirm the mounts before installing:

```sh
findmnt -R /mnt
lsblk -f
```

---

## 4. Fill in the UUIDs in this repo

`hosts/framework13/hardware-configuration.nix` has two placeholders. Replace
them with the UUIDs from `blkid`:

```sh
blkid -s UUID -o value "${disk}p1"  # EFI UUID  -> REPLACE-WITH-EFI-UUID
blkid -s UUID -o value "${disk}p2"  # LUKS UUID -> REPLACE-WITH-LUKS-UUID
```

Use the UUID of the **encrypted partition** (`p2`) for
`boot.initrd.luks.devices.cryptroot.device`, not the UUID of the btrfs
filesystem inside the mapper. Do not use `/dev/nvme0n1p2` directly; device names
can change between boots.

The checked-in scaffold already declares:

- `boot.loader.systemd-boot.enable = true`
- `boot.initrd.luks.devices.cryptroot.device = "/dev/disk/by-uuid/<LUKS-UUID>"`
- `/`, `/home` and `/var` as btrfs subvolumes on `/dev/mapper/cryptroot`
- `/boot` as the unencrypted FAT32 EFI partition

If you prefer ext4 or a different subvolume scheme, edit that file to match
what you created in step 3.

---

## 5. Install

From a checkout of this repo, after replacing the UUID placeholders in step 4:

```sh
nixos-install --flake .#framework13 --no-root-passphrase
```

You can also install from a fork/branch that contains your UUIDs:

```sh
nixos-install --flake github:YOUR_USER/nixos-configurations#framework13 --no-root-passphrase
```

Do not install from the unmodified upstream `main` branch: its checked-in UUID
placeholders are not valid device paths, so the installed system cannot unlock
or mount the encrypted root. Commit the UUID changes to your own branch first.

`--no-root-passphrase` avoids setting a separate root password; the `jeblas`
account comes from `lib/users.nix` with a `hashedPassword`, and can use `sudo`.
If you want a root password instead, omit the flag.

---

## 6. First boot

```sh
reboot
```

Remove the USB stick when prompted. You should be asked for the LUKS
passphrase, then see the greetd login prompt.

Log in as `jeblas`, then verify:

```sh
hostnamectl                     # framework (see `hostName` in flake.nix)
findmnt -R /
sudo cryptsetup status cryptroot
```

Check that the hardware module did its job:

```sh
systemctl status fwupd
fwupdmgr get-devices
cat /sys/power/mem_sleep
nmcli device status
```

Test suspend once with `systemctl suspend`, then wake the laptop and confirm
the session resumes cleanly. Closing the lid should do the same thing via
`devices/laptop.nix`.

---

## 7. Firmware updates

The Framework module enables `fwupd`, and `devices/laptop.nix` keeps it on.
After the first successful boot:

```sh
fwupdmgr refresh
fwupdmgr update
```

Firmware updates may reboot or require a cold boot. Keep the live USB available
in case an update needs recovery, as described in
[nixos-hardware's Framework notes](https://github.com/NixOS/nixos-hardware/blob/master/framework/README.md).

---

## 8. Day-to-day rebuilds

Keep a checkout of this repo and switch from it:

```sh
sudo nixos-rebuild switch --flake /path/to/nixos-configurations#framework13
```

If you edit `lib/users.nix` to change the password hash, rebuild from a
checkout and log in with the new credential. `modules/nixos/users.nix` sets
`mutableUsers = false`, so `passwd` changes are not persistent.

---

## Optional: TRIM / discard

Full-disc TRIM on an encrypted NVMe is a security trade-off: it can reveal
which blocks are unused. It is off by default here. If you accept that, add to
`hosts/framework13/hardware-configuration.nix`:

```nix
boot.initrd.luks.devices.cryptroot.allowDiscards = true;
```

and append `"discard"` to the btrfs mount options for `/`, `/home` and `/var`.
Then rebuild. Do not add the LUKS `discard` mount option unless the initrd
device also allows discards.

---

## Recovery cheat sheet

If the system will not boot after an update:

1. Boot the same NixOS USB.
2. Unlock and mount the existing install:

   ```sh
   cryptsetup open /dev/disk/by-uuid/<LUKS-UUID> cryptroot
   mount -o subvol=@,compress=zstd:1,ssd /dev/mapper/cryptroot /mnt
   mount /dev/disk/by-uuid/<EFI-UUID> /mnt/boot
   mount -o subvol=@home,compress=zstd:1,ssd /dev/mapper/cryptroot /mnt/home
   mount -o subvol=@var,compress=zstd:1,ssd /dev/mapper/cryptroot /mnt/var

   for dir in dev proc sys; do
     mount --rbind "/$dir" "/mnt/$dir"
     mount --make-rslave "/mnt/$dir"
   done
   ```

3. Re-enter and rebuild:

   ```sh
   nixos-enter --root /mnt
   nixos-rebuild switch --flake /path/to/nixos-configurations#framework13
   ```
