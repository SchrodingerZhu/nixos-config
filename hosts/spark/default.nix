# Host assembly for "spark" — Dell Pro Max with GB10 (NVIDIA DGX Spark platform).
{
  inputs,
  lib,
  sketch,
  ...
}:
{
  imports = [
    ./hardware.nix
    inputs.dgx-spark.nixosModules.dgx-spark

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
    ../../modules/system/claude-desktop.nix
    ../../modules/system/agentic-writing.nix
  ];

  # --- Identity / locale / time ---
  networking.hostName = "spark";
  networking.hostId = "f08e87d5"; # ZFS pool owner id for THIS machine (do not reuse)

  sketch.storage.vdevs = sketch.lib.zfs.single { nvme0 = "/dev/nvme0n1"; };
  sketch.kernel = "nvidia-gb10";
  sketch.timeZone = "America/New_York"; # stationary host

  # NVIDIA kernel (4K pages, as DGX OS ships it), open driver, container
  # toolkit and fwupd come from the module. The driver stays on its default
  # memory mode (CDMM). No fanControl: its driver needs the embedded
  # controller of NVIDIA's own DGX Spark and does not load on the Dell board.
  hardware.dgx-spark.enable = true;
  services.dgx-dashboard.enable = lib.mkForce false;

  # The module turns on the DNS server of the podman network. It cannot bind
  # port 53 on the bridge, because the dnsmasq of vpn.nix listens on every
  # interface, and then no container starts. The other hosts run without it.
  virtualisation.podman.defaultNetwork.settings.dns_enabled = lib.mkForce false;

  # Keep /run/restic-snapshot paths consistent with existing restic snapshots
  # (originally enabled for ZFS 2.4.4 .zfs/snapshot ELOOP on 7.0).
  backupProton.mountSnapshots = true;

  # Prebuilt NVIDIA kernel and driver from the maintainer of the module.
  nix.settings = {
    extra-substituters = [ "https://graham33.cachix.org" ];
    extra-trusted-public-keys = [ "graham33.cachix.org-1:DqH72VpwSrACa3+L9eqh4bixjWx9IQUaxQtRh4gtkX8=" ];
  };

  system.stateVersion = "26.11";
}
