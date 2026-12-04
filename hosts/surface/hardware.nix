# Hardware bits for "groupoid" — Microsoft Surface Pro, 11th Edition (model 2076).
#   * Snapdragon X Elite (X1E80100, 12x Oryon) + Adreno X1-85, OLED panel.
#   * Qualcomm WCN7850 Wi-Fi 7 + Bluetooth.
#   * Single M.2 2230 NVMe.
# disko owns all filesystems. This file has no filesystem settings, so the
# installer image imports it too (see installer.nix).
{ lib, pkgs, ... }:
let
  firmware = pkgs.callPackage ../../packages/surface-pro-11-firmware.nix { };
in
{
  nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";

  # Linux cannot use the ACPI tables of this machine; the boot loader gives the
  # kernel this device tree. The X Elite model has the OLED panel; the X Plus
  # model with the LCD panel is qcom/x1p64100-microsoft-denali.dtb.
  hardware.deviceTree = {
    enable = true;
    name = "qcom/x1e80100-microsoft-denali-oled.dtb";
  };

  boot.kernelParams = [
    # The kernel must not stop the clocks and power domains that the firmware
    # started and that no driver has taken over yet (the display is one).
    "clk_ignore_unused"
    "pd_ignore_unused"
    # As on the Surface Pro 11 image of the linux-surface-pro-11 project.
    "arm64.nopauth"
    # The firmware announces a TPM that Linux has no driver for; without this
    # systemd waits for the device.
    "systemd.mask=tpm2.target"
    # The firmware also offers the deep sleep state (suspend to RAM), and the
    # kernel then prefers it, but the machine does not wake from it.
    "mem_sleep_default=s2idle"
  ];
  # zfs-usb-unlock.nix turns this on for the hosts with a TPM.
  boot.initrd.systemd.tpm2.enable = lib.mkForce false;

  boot.kernelPatches = [
    {
      # The patch queue of the linux-sp11 project for this model: touchscreen
      # and pen, performance profile, and fixes for sound, USB-C and the
      # Wi-Fi rfkill input. Most of it is under review for mainline; the file
      # names its source. It is for the kernel version of the nixpkgs pin, so
      # check it with every kernel update and drop what mainline has.
      name = "surface-pro-11";
      patch = ../../packages/linux-surface-pro-11.patch;
      structuredExtraConfig = with lib.kernel; {
        SPI_HID = module;
        SPI_HID_OF = module;
      };
    }
  ];

  hardware.firmware = [ firmware ];

  # Stage 1 must show the passphrase prompt and take the answer from the Type
  # Cover or from the USB stick:
  #   * display: the picture that the firmware set up (simpledrm). The Linux
  #     display driver is complete only with the drivers of stage 2, and its
  #     panel driver alone turns the firmware's picture off, so stage 1 has
  #     neither. It has the two clock controllers: the kernel stops waiting
  #     for missing drivers some seconds after the last driver load, and that
  #     time ends at the passphrase prompt. A GPU that then starts before its
  #     clock controller fails, and the display driver fails with it;
  #   * Type Cover: the Surface embedded controller (SAM) and its HID drivers;
  #   * USB-C: the PHYs of the two ports.
  # The audio DSP holds the USB-C port controller. Its driver (qcom_q6v5_pas)
  # and its firmware are not in stage 1: when the DSP starts, it resets the
  # ports, and the ports work again only when the complete port controller
  # stack of stage 2 runs. Without the DSP the ports stay as the firmware set
  # them, and a stick that was present at power-on stays usable.
  boot.initrd.kernelModules = [
    "gpucc_x1e80100"
    "dispcc_x1e80100"
    "surface_aggregator"
    "surface_aggregator_registry"
    "surface_aggregator_hub"
    "surface_hid"
    "surface_kbd"
  ];
  boot.initrd.availableKernelModules = [
    "nvme"
    "phy_qcom_qmp_pcie"
    "i2c_qcom_geni"
    "ps883x"
    "phy_qcom_qmp_combo"
    "phy_qcom_qmp_usb"
    "phy_snps_eusb2"
    "phy_qcom_eusb2_repeater"
    "uas"
  ];

  # The embedded controller and the DSP both report the battery. Keep the
  # Surface driver: it also gives the cycle count and the serial number.
  boot.blacklistedKernelModules = [ "qcom_battmgr" ];
}
