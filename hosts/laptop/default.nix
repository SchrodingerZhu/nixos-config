# Host assembly for "manifold" — ASUS ROG Flow Z13 (GZ302EA), Strix Halo laptop.
{ inputs, pkgs, ... }:
{
  imports = [
    ./hardware.nix
    ./disko.nix
    inputs.disko.nixosModules.disko
    inputs.impermanence.nixosModules.impermanence

    ../../modules/system/cpu-amd.nix
    ../../modules/system/desktop.nix
    ../../modules/system/users.nix
    ../../modules/system/boot.nix
    ../../modules/system/kernel.nix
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
    ../../modules/system/laptop.nix
    ../../modules/system/mobile.nix
    ../../modules/system/zfs-usb-unlock.nix
    ../../modules/system/ddc.nix
    ../../modules/system/ups-client.nix
    ../../modules/system/timezone.nix
    ../../modules/system/sccache.nix
    ../../modules/system/vpn.nix
    ../../modules/system/embedded-dev.nix
    ../../modules/system/packages.nix
    ../../modules/system/claude-desktop.nix
    ../../modules/system/guest.nix
    ../../modules/system/agentic-writing.nix
    ../../modules/system/sketch-control-panel.nix
  ];

  # --- Identity / locale / time ---
  networking.hostName = "manifold";
  networking.hostId = "84502e96"; # ZFS pool owner id for THIS machine (do not reuse)
  # time.timeZone deliberately unset: automatic-timezoned owns it (modules/system/timezone.nix)

  # 32-bit graphics for Steam.
  hardware.graphics.enable32Bit = true;

  # --- Steam (system module: FHS env, controller udev rules, 32-bit libs) ---
  # Bare pkgs.steam in home.packages would miss this integration. The game
  # library lives in ~/.local/share/Steam (safe/home dataset) -> persists.
  programs.steam.enable = true;

  # Track nixos-unstable. stateVersion pinned to the install-time release.
  system.stateVersion = "25.11";
}
