# Boot: systemd-boot (UEFI), systemd-stage-1 initrd.
{ ... }:
{
  boot.loader.systemd-boot = {
    enable = true;
    # 1G ESP + large kernels -> keep a modest number of generations.
    configurationLimit = 5;
  };
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.efi.efiSysMountPoint = "/boot";

  hardware.enableRedistributableFirmware = true;
}
