{ pkgs, lib, ... }:

# Removable-media helper for the waybar `custom/removable` module.
#
#   disk-menu status   Waybar JSON for the bar. Prints nothing at all when no
#                      removable filesystem is attached, which is how waybar
#                      hides the module (empty output hides a custom module
#                      regardless of `hide-empty-text`); otherwise one line
#                      with the disk glyph and the class `mounted` or
#                      `unmounted`.
#   disk-menu menu     wofi menu that mounts or unmounts the attached
#                      removable filesystems. It stays open until Esc, so a
#                      card can be mounted, checked and unmounted again
#                      without going back to the bar.
#
# udiskie (services.udiskie) already mounts on insert. This covers what it
# leaves behind: a filesystem it refused (dirty ext4, unsupported type) and
# unmounting without reaching for a terminal.
pkgs.writeShellScriptBin "disk-menu" ''
  export PATH="${lib.makeBinPath [
    pkgs.coreutils
    pkgs.jq
    pkgs.libnotify
    pkgs.udisks
    pkgs.util-linux
    pkgs.wofi
  ]}:$PATH"
  set -eu

  # One tab-separated row per removable filesystem:
  #   device  fstype  size  label  mountpoint (empty when unmounted)
  #
  # RM is the flag udisksd itself keys "removable" off (HOTPLUG would also
  # match NVMe, which reports it as hot-pluggable). The fstypes udisksd cannot
  # mount are dropped, so swap or a RAID/LUKS member never turns up as a
  # mount button.
  collect() {
    lsblk --json --output PATH,TYPE,FSTYPE,LABEL,SIZE,MOUNTPOINTS,RM |
      jq -r '
        [ .. | objects
          | select(.type == "part" or .type == "disk")
          | select(.rm == true)
          | select((.fstype // "") != "")
          | select(.fstype | test("^(swap|zfs_member|linux_raid_member|LVM2_member|crypto_LUKS|bcache)$") | not)
          | [ .path, .fstype, .size, (.label // ""),
              ([ .mountpoints[] | select(. != null) ] | first // "") ]
        ] | .[] | @tsv'
  }

  rows=$(collect)

  # Label for display only; freshly formatted cards usually have none, so fall
  # back to the device node, which is the key used for every action anyway.
  shown_name() {
    if [ -n "$2" ]; then printf '%s' "$2"; else basename "$1"; fi
  }

  case "''${1:-status}" in
    status)
      # Nothing attached: empty output, waybar hides the module.
      if [ -z "$rows" ]; then
        exit 0
      fi

      unmounted=0
      tooltip=""
      while IFS=$'\t' read -r dev fstype size label mountpoint; do
        [ -n "$dev" ] || continue
        shown=$(shown_name "$dev" "$label")
        if [ -n "$mountpoint" ]; then
          tooltip+="$shown ($size, $fstype) mounted at $mountpoint"$'\n'
        else
          unmounted=$((unmounted + 1))
          tooltip+="$shown ($size, $fstype) not mounted"$'\n'
        fi
      done <<<"$rows"

      if [ "$unmounted" -gt 0 ]; then
        class=unmounted
        hint="Click to mount"
      else
        class=mounted
        hint="Click to unmount"
      fi

      jq -cn --arg class "$class" --arg tooltip "$tooltip$hint" \
        '{text: "🖴", class: $class, tooltip: $tooltip}'
      ;;

    menu)
      while :; do
        if [ -z "$rows" ]; then
          notify-send -a disk-menu "No removable media attached"
          exit 0
        fi

        entries=()
        while IFS=$'\t' read -r dev fstype size label mountpoint; do
          [ -n "$dev" ] || continue
          shown=$(shown_name "$dev" "$label")
          if [ -n "$mountpoint" ]; then
            entries+=("Unmount  $dev  $shown  $size $fstype  at $mountpoint")
          else
            entries+=("Mount    $dev  $shown  $size $fstype")
          fi
        done <<<"$rows"

        # Esc or an empty selection leaves; anything else acts and comes back
        # with a fresh list, so the menu stays open until the user is done.
        choice=$(printf '%s\n' "''${entries[@]}" |
          wofi --dmenu --insensitive --prompt Disks) || exit 0
        [ -n "$choice" ] || exit 0

        # "<action>  <device>  ..." — a device path never contains whitespace,
        # so the first two fields decide what to do, the rest is decoration.
        read -r action dev _

        case "$action" in
          Mount) verb=mount ;;
          Unmount) verb=unmount ;;
          *) exit 0 ;;
        esac

        # udiskie announces success on its own; only failures need a popup.
        # A failure is not fatal here: the list is rebuilt and the user can
        # pick something else.
        if ! out=$(udisksctl "$verb" --block-device "$dev" 2>&1); then
          notify-send -a disk-menu -u critical "Cannot $verb $dev" "$out"
        fi

        # Give udisksd a moment to publish the new state before re-reading it,
        # and keep a held Enter from toggling the same device straight back.
        sleep 1
        rows=$(collect)
      done
      ;;

    *)
      printf 'usage: disk-menu [status|menu]\n' >&2
      exit 2
      ;;
  esac
''
