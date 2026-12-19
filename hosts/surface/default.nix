# Host assembly for "groupoid" — Microsoft Surface Pro, 11th Edition (Snapdragon X Elite).
{ lib, sketch, ... }:
{
  imports = [
    ./hardware.nix
    ./audio.nix
    ./bluetooth.nix
    ./power.nix
    ./crash-capture.nix

    ../../modules/system/common.nix
    ../../modules/system/users.nix
    ../../modules/system/nix.nix
    ../../modules/system/network.nix
    ../../modules/system/sshd.nix
    ../../modules/system/backup-proton.nix
    ../../modules/system/ddc.nix
    ../../modules/system/ups-client.nix
    ../../modules/system/sccache.nix
    ../../modules/system/vpn.nix
    ../../modules/system/embedded-dev.nix
    ../../modules/system/packages.nix
    ../../modules/system/agentic-writing.nix
  ];
  # Not imported: claude-desktop.nix. Its Cowork tasks need KVM, and the
  # firmware of this machine starts Linux without the hypervisor mode.

  # --- Identity / locale / time ---
  networking.hostName = "groupoid";
  networking.hostId = "91983bda"; # ZFS pool owner id for THIS machine (do not reuse)

  sketch.storage.vdevs = sketch.lib.zfs.single { nvme0 = "/dev/nvme0n1"; };
  sketch.kernel = "snapdragon-x";
  sketch.mobile.enable = true;
  # sketch.timeZone unset: the zone follows the location.

  # The kernel can change the UEFI boot entries on only some Snapdragon
  # machines. Without them the firmware starts the default loader path, which
  # systemd-boot always installs.
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;

  # Touchscreen and pen: the digitizer sends raw data, and this service turns
  # it into touch and pen events.
  services.iptsd.enable = true;

  system.stateVersion = "26.11";
}
