# Host assembly for "presheaf" — AMD Ryzen 9 9950X workstation.
{ inputs, lib, pkgs, ... }:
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
    ../../modules/system/vpn.nix
    ../../modules/system/zrepl.nix
    ../../modules/system/backup-proton.nix
    ../../modules/system/ddc.nix
    ../../modules/system/ups-server.nix
    ../../modules/system/zfs-usb-unlock.nix
    ../../modules/system/seaweedfs.nix
    ../../modules/system/sccache.nix
    ../../modules/system/embedded-dev.nix
    ../../modules/system/packages.nix
    ../../modules/system/claude-desktop.nix
    ../../modules/system/guest.nix
    ../../modules/system/agentic-writing.nix
    ../../modules/system/cloudflared-tunnel.nix
  ];

  # --- Identity / locale / time ---
  networking.hostName = "presheaf";
  networking.hosts."127.0.0.2" = lib.mkAfter [ "workstation" ];
  networking.hostId = "d7d9d8b0"; # ZFS pool owner id for THIS machine (do not reuse)

  # Mirrored ESP: keep the secondary ESP (/boot-fallback on the other NVMe)
  # byte-for-byte in sync after every bootloader install, so the box still boots
  # if the primary NVMe dies. (The ZFS pool is a non-redundant stripe, but the
  # ESPs are not.) Workstation-only -- the laptop is single-disk.
  boot.loader.systemd-boot.extraInstallCommands = ''
    ${pkgs.rsync}/bin/rsync -a --delete /boot/EFI/ /boot-fallback/EFI/
    ${pkgs.rsync}/bin/rsync -a --delete /boot/loader/ /boot-fallback/loader/
  '';

  # Static zone, NOT modules/system/timezone.nix: geolocation is unusable here.
  # beacondb doesn't know the local APs (verified: "fallback":"ipf") and the
  # IP fallback sees the ProtonVPN exit (San Jose), so automatic-timezoned
  # kept picking America/Los_Angeles. The box is stationary — pin it.
  time.timeZone = "America/New_York";

  # 32-bit graphics for Steam.
  hardware.graphics.enable32Bit = true;

  # --- Steam (system module: FHS env, controller udev rules, 32-bit libs) ---
  # Bare pkgs.steam in home.packages would miss this integration. The game
  # library lives in ~/.local/share/Steam (safe/home dataset) -> persists.
  programs.steam.enable = true;

  # The guest accounts take the user keys of manifold on this host only; the
  # other hosts give them no remote login. The keys in /home/<name>/.ssh are
  # not managed here.
  users.users = lib.genAttrs [ "guest" "visitor" ] (_: {
    openssh.authorizedKeys.keys = import ../../modules/system/manifold-user-keys.nix;
  });

  # Track nixos-unstable. stateVersion pinned to the install-time release.
  system.stateVersion = "25.11";
}
