# Host assembly for "manifold" — ASUS ROG Flow Z13 (GZ302EA), Strix Halo laptop.
{ sketch, ... }:
{
  imports = [
    ./hardware.nix

    ../../modules/system/cpu-amd.nix
    ../../modules/system/common.nix
    ../../modules/system/users.nix
    ../../modules/system/nix.nix
    ../../modules/system/network.nix
    ../../modules/system/sshd.nix
    ../../modules/system/backup-proton.nix
    ../../modules/system/laptop.nix
    ../../modules/system/ddc.nix
    ../../modules/system/ups-client.nix
    ../../modules/system/sccache.nix
    ../../modules/system/vpn.nix
    ../../modules/system/embedded-dev.nix
    ../../modules/system/packages.nix
    ../../modules/system/claude-desktop.nix
    ../../modules/system/agentic-writing.nix
    ../../modules/system/sketch-control-panel.nix
  ];

  # The hardware report (nixos-facter, serial numbers removed): Sketch's
  # hardware rules read it, for example to load amdgpu in the initrd so that
  # the boot screen draws on the GPU from the start.
  hardware.facter.reportPath = ./facter.json;

  # --- Identity / locale / time ---
  networking.hostName = "manifold";
  networking.hostId = "84502e96"; # ZFS pool owner id for THIS machine (do not reuse)

  # Single NVMe (WD PC SN5000S, 1 TB); the Z13 has one M.2 slot.
  sketch.storage.vdevs = sketch.lib.zfs.single {
    nvme0 = "/dev/disk/by-id/nvme-WD_PC_SN5000S_SDEQTSJ-1T00-1002_25472A800077";
  };
  sketch.kernel = "cachyos-zen4"; # Zen 5 (Strix Halo)
  sketch.mobile.enable = true;
  # sketch.timeZone unset: the zone follows the location.

  # 32-bit graphics for Steam.
  hardware.graphics.enable32Bit = true;

  # --- Steam (system module: FHS env, controller udev rules, 32-bit libs) ---
  # Bare pkgs.steam in home.packages would miss this integration. The game
  # library lives in ~/.local/share/Steam (safe/home dataset) -> persists.
  programs.steam.enable = true;

  # Track nixos-unstable. stateVersion pinned to the install-time release.
  system.stateVersion = "25.11";
}
