# Installer image for "spark": the NixOS ISO with the NVIDIA kernel.
#
# Build (on an aarch64 host):  nix build .#spark-installer
{ inputs, target, lib, modulesPath, ... }:
{
  imports = [
    ../../installer/module.nix
    (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix")
    inputs.dgx-spark.nixosModules.dgx-spark
    inputs.sketch.nixosModules.kernel
  ];

  nixpkgs.hostPlatform = "aarch64-linux";

  # Same kernel and driver as the installed system.
  sketch.kernel = "nvidia-gb10";
  hardware.dgx-spark.enable = true;
  services.dgx-dashboard.enable = lib.mkForce false;
  # The installer profile asks for every storage driver; the NVIDIA kernel
  # does not have all of them. List what this machine needs to boot from USB.
  hardware.enableAllHardware = lib.mkForce false;
  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "xhci_plat_hcd"
    "uas"
    "usb_storage"
    "usbhid"
    "hid_generic"
    "sd_mod"
    "nvme"
  ];

  isoImage.storeContents = [ target.config.system.build.toplevel ];
  # zstd: the image is large and is built and read once.
  isoImage.squashfsCompression = "zstd -Xcompression-level 6";
  image.baseName = lib.mkForce "spark-installer";
}
