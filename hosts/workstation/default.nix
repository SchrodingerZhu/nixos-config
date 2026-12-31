# Host assembly for "presheaf" — AMD Ryzen 9 9950X workstation.
{ lib, sketch, ... }:
{
  imports = [
    ./hardware.nix

    ../../modules/system/cpu-amd.nix
    ../../modules/system/common.nix
    ../../modules/system/users.nix
    ../../modules/system/nix.nix
    ../../modules/system/network.nix
    ../../modules/system/sshd.nix
    ../../modules/system/vpn.nix
    ../../modules/system/backup-proton.nix
    ../../modules/system/ddc.nix
    ../../modules/system/ups-server.nix
    ../../modules/system/seaweedfs.nix
    ../../modules/system/sccache.nix
    ../../modules/system/embedded-dev.nix
    ../../modules/system/packages.nix
    ../../modules/system/claude-desktop.nix
    ../../modules/system/agentic-writing.nix
    ../../modules/system/cloudflared-tunnel.nix
    ../../modules/system/terraria.nix
  ];

  # --- Identity / locale / time ---
  networking.hostName = "presheaf";
  networking.hosts."127.0.0.2" = lib.mkAfter [ "workstation" ];
  networking.hostId = "d7d9d8b0"; # ZFS pool owner id for THIS machine (do not reuse)

  # Two NVMe SSDs as a stripe (RAID 0, no redundancy; confirmed with the
  # operator). The ESPs are mirrored by Sketch.
  sketch.storage.vdevs = sketch.lib.zfs.stripe {
    nvme0 = "/dev/disk/by-id/nvme-eui.00000006240507979c2d4905500010eb";
    nvme1 = "/dev/disk/by-id/nvme-eui.00000006240507979c2d4905500010e2";
  };

  sketch.kernel = "cachyos-zen4"; # Zen 5 (9950X)

  # S3 cache data and metadata; mounted before the services can start.
  disko.devices.zpool.rpool.datasets."safe/seaweedfs" = {
    type = "zfs_fs";
    mountpoint = "/var/lib/seaweedfs";
    options = {
      quota = "400G";
      compression = "zstd";
      dedup = "off";
      recordsize = "128K";
      sync = "standard";
    };
  };

  # Static zone: geolocation is unusable here.
  # beacondb doesn't know the local APs (verified: "fallback":"ipf") and the
  # IP fallback sees the ProtonVPN exit (San Jose), so automatic-timezoned
  # kept picking America/Los_Angeles. The box is stationary — pin it.
  sketch.timeZone = "America/New_York";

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
