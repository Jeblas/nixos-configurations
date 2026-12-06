#!/usr/bin/env bash
# Build the Raspberry Pi 5 SD-card image and/or flash it to a card.
#
#   ./scripts/rpi5-sd.sh build              # build the image only
#   ./scripts/rpi5-sd.sh flash /dev/sdX     # flash the last build
#   ./scripts/rpi5-sd.sh all /dev/sdX       # build, then flash
#
# The image is nixosConfigurations.rpi5.config.system.build.sdImage from
# hosts/rpi5 (compressed to .img.zst). Override the host with RPI_HOST=<name>.
#
# Options:
#   -y, --yes   do not ask for confirmation before writing to the device
#   -h, --help  show this help
#
# The rpi5 image is aarch64-linux. modules/nixos/binfmt.nix enables binfmt
# emulation on x86_64 hosts so they can build it locally; otherwise use a
# remote aarch64 builder.
set -euo pipefail

HOST="${RPI_HOST:-rpi5}"
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_ATTR="nixosConfigurations.${HOST}.config.system.build.sdImage"
IMAGE_DIR="$REPO_DIR/result/sd-image"

ASSUME_YES=0
CMD=""
DEVICE=""

die() { printf 'error: %s\n' "$*" >&2; exit 1; }

usage() {
  awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' \
    "${BASH_SOURCE[0]}"
}

# --- argument parsing -------------------------------------------------------
while (($#)); do
  case "$1" in
    -y | --yes)
      ASSUME_YES=1
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    build | flash | all)
      [[ -z "$CMD" ]] || die "only one command may be given (saw '$CMD' and '$1')"
      CMD="$1"
      ;;
    -*)
      die "unknown option: $1 (try --help)"
      ;;
    *)
      [[ -z "$DEVICE" ]] || die "unexpected argument: $1"
      DEVICE="$1"
      ;;
  esac
  shift
done

[[ -n "$CMD" ]] || { usage >&2; exit 1; }

case "$CMD" in
  flash | all) [[ -n "$DEVICE" ]] || die "usage: $0 $CMD /dev/sdX" ;;
  build) [[ -z "$DEVICE" ]] || die "build does not take a device" ;;
esac

# --- helpers ----------------------------------------------------------------
build_image() {
  command -v nix >/dev/null 2>&1 || die "nix is not on PATH"
  printf '==> building %s SD image\n' "$HOST"
  (cd "$REPO_DIR" && nix build ".#$BUILD_ATTR")
  printf '    result -> %s\n' "$(readlink -f "$REPO_DIR/result")"
}

# Newest .img.zst (preferred) or .img under result/sd-image.
find_image() {
  local images=()
  shopt -s nullglob
  images=("$IMAGE_DIR"/*.img.zst "$IMAGE_DIR"/*.img)
  shopt -u nullglob
  ((${#images[@]})) || die "no image in $IMAGE_DIR; run '$0 build' first"
  ls -t "${images[@]}" | head -n1
}

flash_image() {
  local image="$1"
  local dev="$2"
  local root_src root_disk

  [[ -e "$dev" ]] || die "$dev does not exist"
  dev="$(readlink -f -- "$dev")"
  [[ -b "$dev" ]] || die "$dev is not a block device"

  # Never write to the disk that backs the running system.
  root_src="$(findmnt -n -o SOURCE / 2>/dev/null || true)"
  if [[ -n "$root_src" ]]; then
    root_disk="/dev/$(lsblk -no PKNAME "$root_src" 2>/dev/null | head -n1)"
    if [[ "$root_disk" != "/dev/" && "$dev" == "$root_disk" ]]; then
      die "refusing to overwrite $dev: it backs /"
    fi
  fi

  # Refuse a device (or any of its partitions) that is currently mounted.
  if lsblk -nlo MOUNTPOINT "$dev" | grep -qv '^$'; then
    die "refusing to overwrite $dev: it or one of its partitions is mounted"
  fi

  printf '==> target device\n'
  lsblk -o NAME,SIZE,MODEL,TYPE "$dev"

  if ((!ASSUME_YES)); then
    printf '\nAbout to write:\n  %s\nto:\n  %s\n' "$image" "$dev"
    read -r -p 'This erases the device. Continue? [y/N] ' reply
    [[ "$reply" =~ ^[Yy]$ ]] || die "aborted"
  fi

  command -v sudo >/dev/null 2>&1 || die "sudo is not on PATH"

  printf '==> flashing %s\n' "$(basename "$image")"
  if [[ "$image" == *.zst ]]; then
    command -v zstd >/dev/null 2>&1 || die "zstd is not on PATH"
    zstd -dc -- "$image" | sudo dd of="$dev" bs=4M status=progress conv=fsync
  else
    sudo dd if="$image" of="$dev" bs=4M status=progress conv=fsync
  fi
  sync
  printf '==> done; %s is ready to boot\n' "$dev"
}

# --- main -------------------------------------------------------------------
case "$CMD" in
  build)
    build_image
    ;;
  flash)
    image="$(find_image)"
    flash_image "$image" "$DEVICE"
    ;;
  all)
    build_image
    image="$(find_image)"
    flash_image "$image" "$DEVICE"
    ;;
esac
