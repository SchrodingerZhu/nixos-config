#!/usr/bin/env bash
# Write an installer disk image to a USB stick and add the ZFSKEY partition
# with the secrets of the host (made by installer/pack-secrets.sh).
# This ERASES the stick. Run as root.
#
# Usage: write-stick.sh <installer image> <host>-secrets.tar.gpg <stick device>
#
# Needs gptfdisk, dosfstools and mtools in PATH.
set -euo pipefail

image=$1
secrets=$2
stick=$3

[ "$(id -u)" = 0 ] || { echo "Run as root."; exit 1; }
[ -b "$stick" ] || { echo "$stick is not a block device."; exit 1; }
[ "$(lsblk -dno TRAN "$stick")" = usb ] || { echo "$stick is not a USB device."; exit 1; }

lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL "$stick"
echo
read -r -p "Type \"erase\" to write the installer to $stick: " answer
[ "$answer" = erase ] || { echo "Stopped. Nothing was changed."; exit 1; }

dd if="$image" of="$stick" bs=4M conv=fsync oflag=direct status=progress

# The image is smaller than the stick: move the backup partition table to the
# end of the stick, then add the key partition after the image.
sgdisk --move-second-header "$stick"
sgdisk --new=0:0:+256M --typecode=0:0700 --change-name=0:ZFSKEY "$stick"
partprobe "$stick" 2>/dev/null || true
udevadm settle
key=$(lsblk -lnpo NAME,PARTLABEL "$stick" | awk '$2 == "ZFSKEY" { print $1 }')
[ -b "$key" ] || { echo "The ZFSKEY partition did not appear."; exit 1; }

mkfs.vfat -n ZFSKEY "$key" >/dev/null
mcopy -i "$key" "$secrets" "::$(basename "$secrets")"
sync
blockdev --flushbufs "$stick"

# Read the image back from the stick; the first megabyte has the partition
# table, which is different on the stick.
echo "Verifying..."
size=$(stat -c %s "$image")
cmp <(tail -c +1048577 "$image") <(tail -c +1048577 "$stick" | head -c $((size - 1048576)))
sgdisk --verify "$stick" | tail -n 3

# Stop the stick, so that it has written its cache before you remove it.
echo 1 > "/sys/block/$(basename "$stick")/device/delete"
echo "The stick is ready and stopped. You can remove it."
