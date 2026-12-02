# Hardware bits for "spark" — Dell Pro Max with GB10.
#   * NVIDIA GB10 (10x Cortex-X925 + 10x Cortex-A725, Blackwell GPU), 128 GB unified memory.
#   * Single NVMe.
# disko owns all filesystems.
{ lib, modulesPath, ... }:
{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  # NVMe + USB HID + storage bits needed in initrd to unlock the ZFS pool.
  # The GB10 has platform xHCI controllers next to the PCI ones.
  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "xhci_plat_hcd"
    "usbhid"
    "hid_generic"
    "uas"
    "usb_storage"
    "sd_mod"
  ];

  nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";
}
