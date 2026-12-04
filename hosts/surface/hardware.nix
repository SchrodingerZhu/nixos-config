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
  ];
  # zfs-usb-unlock.nix turns this on for the hosts with a TPM.
  boot.initrd.systemd.tpm2.enable = lib.mkForce false;

  boot.kernelPatches = [
    {
      # The rfkill input of the Wi-Fi chip always reads "radio off" on this
      # board. In mainline from 7.4; remove this patch then.
      name = "ath12k-skip-rfkill-on-surface";
      patch = pkgs.fetchpatch {
        url = "https://github.com/torvalds/linux/commit/5949d1910f13c20f6ebcd26eec9e0c02cb4951aa.patch";
        hash = "sha256-7P1IhNiUZu1eaMf4wtTQ9Wj52oLVo8Si7tnmvv8ojO4=";
      };
    }
  ];

  hardware.firmware = [ firmware ];

  # Stage 1 must show the passphrase prompt and take the answer from the Type
  # Cover or from the USB stick:
  #   * display: the GPU and display driver with its clocks, PHY and panel;
  #   * Type Cover: the Surface embedded controller (SAM) and its HID drivers;
  #   * USB-C: the port controller is in the audio DSP, so the DSP must start.
  boot.initrd.kernelModules = [
    "gpucc_x1e80100"
    "dispcc_x1e80100"
    "phy_qcom_edp"
    "panel_samsung_atna33xc20"
    "msm"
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
    "qcom_q6v5_pas"
    "qcom_pd_mapper"
    "qrtr"
    "pmic_glink"
    "pmic_glink_altmode"
    "ucsi_glink"
    "ps883x"
    "phy_qcom_qmp_combo"
    "phy_qcom_qmp_usb"
    "phy_snps_eusb2"
    "phy_qcom_eusb2_repeater"
    "uas"
  ];
  # The initrd builder does not find these files by itself: the device tree
  # names the first three, and the GPU driver selects the last two by chip.
  boot.initrd.extraFirmwarePaths = [
    "qcom/x1e80100/microsoft/qcdxkmsuc8380.mbn"
    "qcom/x1e80100/microsoft/Denali/qcadsp8380.mbn"
    "qcom/x1e80100/microsoft/Denali/adsp_dtb.mbn"
    "qcom/gen70500_sqe.fw"
    "qcom/gen70500_gmu.bin"
  ];

  # The embedded controller and the DSP both report the battery. Keep the
  # Surface driver: it also gives the cycle count and the serial number.
  boot.blacklistedKernelModules = [ "qcom_battmgr" ];
}
