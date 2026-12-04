#!/usr/bin/env bash
# Run an installer image in a QEMU/KVM virtual machine on an aarch64 host: an
# empty NVMe disk, a small USB disk with the ZFSKEY partition, and a software
# TPM. The hardware of the real host is absent.
#
# Usage: vm-test.sh <work-dir> install <installer image> <host>-secrets.tar.gpg
#        vm-test.sh <work-dir> boot
#
# The installer image is an ISO (*.iso) or a raw disk image; the test uses a
# copy of a disk image, because the live system writes to it.
#
# Needs qemu, swtpm, dosfstools and mtools in PATH, and AAVMF (the UEFI
# firmware for aarch64) in $AAVMF.
#
# The serial console is on <work-dir>/serial.sock and the QEMU monitor on
# <work-dir>/monitor.sock. SSH of the installed system is on port 2222.
set -euo pipefail

work=$1
mode=$2
mkdir -p "$work"
cd "$work"

media=()
if [ "$mode" = install ]; then
  image=$3
  secrets=$4
  rm -f disk.qcow2 vars.fd key.img installer.img
  rm -rf tpm
  qemu-img create -q -f qcow2 disk.qcow2 400G
  install -m 644 "$AAVMF/AAVMF_VARS.fd" vars.fd
  truncate -s 64M key.img
  mkfs.vfat -n ZFSKEY key.img >/dev/null
  mcopy -i key.img "$secrets" "::$(basename "$secrets")"
  if [[ $image == *.iso ]]; then
    media=(-drive "if=none,id=installer,format=raw,readonly=on,file=$image")
  else
    cp --sparse=always "$image" installer.img
    chmod u+w installer.img
    media=(-drive if=none,id=installer,format=raw,file=installer.img)
  fi
  media+=(-device usb-storage,drive=installer,bootindex=0)
fi

mkdir -p tpm
swtpm socket --tpm2 --tpmstate dir=tpm --ctrl type=unixio,path=tpm.sock --daemon

exec qemu-system-aarch64 \
  -machine virt,accel=kvm,gic-version=host -cpu host -smp 12 -m 32G \
  -drive "if=pflash,format=raw,readonly=on,file=$AAVMF/AAVMF_CODE.fd" \
  -drive if=pflash,format=raw,file=vars.fd \
  -drive if=none,id=disk,format=qcow2,file=disk.qcow2,discard=unmap \
  -device nvme,drive=disk,serial=install-test,bootindex=1 \
  -device qemu-xhci \
  "${media[@]}" \
  -drive if=none,id=key,format=raw,file=key.img \
  -device usb-storage,drive=key \
  -chardev socket,id=tpm,path=tpm.sock \
  -tpmdev emulator,id=tpm0,chardev=tpm \
  -device tpm-tis-device,tpmdev=tpm0 \
  -device virtio-gpu-pci -device usb-kbd \
  -netdev user,id=net,hostfwd=tcp::2222-:5678 \
  -device virtio-net-pci,netdev=net \
  -display none \
  -serial unix:serial.sock,server=on,wait=off \
  -monitor unix:monitor.sock,server=on,wait=off
