#!/usr/bin/env bash
# Usage:
#   sudo ./02-mount-data-volume.sh <device> --format   # FIRST TIME ONLY (new, empty volume)
#   sudo ./02-mount-data-volume.sh <device>            # re-attached / restored volume
#
# Find <device> with `lsblk`. On Nitro instances (e.g. t3.micro) the extra
# volume usually appears as /dev/nvme1n1 even if you attached it as /dev/sdf.
set -euo pipefail

DEVICE="${1:?Usage: $0 <device> [--format]}"
MOUNT_POINT="/production-data"

if [[ "${2:-}" == "--format" ]]; then
  echo "Creating ext4 filesystem on $DEVICE (this ERASES the volume)..."
  mkfs.ext4 "$DEVICE"
fi

mkdir -p "$MOUNT_POINT"
mount "$DEVICE" "$MOUNT_POINT"
lsblk
echo "Mounted $DEVICE at $MOUNT_POINT"
