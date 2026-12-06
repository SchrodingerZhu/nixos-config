# Host assembly for "groupoid" — Microsoft Surface Pro, 11th Edition (Snapdragon X Elite).
{ inputs, lib, ... }:
{
  imports = [
    ./hardware.nix
    ./audio.nix
    ./bluetooth.nix
    ./power.nix
    ./disko.nix
    inputs.disko.nixosModules.disko
    inputs.impermanence.nixosModules.impermanence

    ../../modules/system/desktop.nix
    ../../modules/system/users.nix
    ../../modules/system/boot.nix
    ../../modules/system/kernel-mainline.nix
    ../../modules/system/sched-ext.nix
    ../../modules/system/zfs.nix
    ../../modules/system/impermanence.nix
    ../../modules/system/nix.nix
    ../../modules/system/fonts.nix
    ../../modules/system/hardening.nix
    ../../modules/system/network.nix
    ../../modules/system/sshd.nix
    ../../modules/system/nix-ld.nix
    ../../modules/system/cowrie.nix
    ../../modules/system/zrepl.nix
    ../../modules/system/backup-proton.nix
    ../../modules/system/mobile.nix
    ../../modules/system/zfs-usb-unlock.nix
    ../../modules/system/ddc.nix
    ../../modules/system/ups-client.nix
    ../../modules/system/timezone.nix
    ../../modules/system/sccache.nix
    ../../modules/system/vpn.nix
    ../../modules/system/embedded-dev.nix
    ../../modules/system/packages.nix
    ../../modules/system/guest.nix
    ../../modules/system/agentic-writing.nix
  ];
  # Not imported: claude-desktop.nix. Its Cowork tasks need KVM, and the
  # firmware of this machine starts Linux without the hypervisor mode.

  # --- Identity / locale / time ---
  networking.hostName = "groupoid";
  networking.hostId = "91983bda"; # ZFS pool owner id for THIS machine (do not reuse)
  # time.timeZone deliberately unset: automatic-timezoned owns it (modules/system/timezone.nix)

  # The kernel can change the UEFI boot entries on only some Snapdragon
  # machines. Without them the firmware starts the default loader path, which
  # systemd-boot always installs.
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;

  # Touchscreen and pen: the digitizer sends raw data, and this service turns
  # it into touch and pen events.
  services.iptsd.enable = true;

  system.stateVersion = "26.11";
}
