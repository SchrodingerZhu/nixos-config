# Host assembly for "spark" — Dell Pro Max with GB10 (NVIDIA DGX Spark platform).
{
  inputs,
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ./hardware.nix
    ./disko.nix
    inputs.disko.nixosModules.disko
    inputs.impermanence.nixosModules.impermanence
    inputs.dgx-spark.nixosModules.dgx-spark

    ../../modules/system/desktop.nix
    ../../modules/system/users.nix
    ../../modules/system/boot.nix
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
    ../../modules/system/zfs-usb-unlock.nix
    ../../modules/system/ddc.nix
    ../../modules/system/ups-client.nix
    ../../modules/system/sccache.nix
    ../../modules/system/vpn.nix
    ../../modules/system/embedded-dev.nix
    ../../modules/system/packages.nix
    ../../modules/system/claude-desktop.nix
    ../../modules/system/guest.nix
    ../../modules/system/agentic-writing.nix
  ];

  # --- Identity / locale / time ---
  networking.hostName = "spark";
  networking.hostId = "f08e87d5"; # ZFS pool owner id for THIS machine (do not reuse)
  time.timeZone = "America/New_York"; # stationary host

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

  # ARM SIMD for ZFS: see packages/zfs-arm64-simd. The same patches go on the
  # user-space package and on the module for the NVIDIA kernel.
  boot.zfs.package = pkgs.zfs.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ import ../../packages/zfs-arm64-simd;
  });
  boot.zfs.modulePackage =
    config.boot.kernelPackages.${config.boot.zfs.package.kernelModuleAttribute}.overrideAttrs
      (old: {
        patches = (old.patches or [ ]) ++ import ../../packages/zfs-arm64-simd;
      });

  # ZFS 2.4.4 on this kernel cannot open .zfs/snapshot directories (ELOOP).
  backupProton.mountSnapshots = true;

  # Prebuilt NVIDIA kernel and driver from the maintainer of the module.
  nix.settings = {
    extra-substituters = [ "https://graham33.cachix.org" ];
    extra-trusted-public-keys = [ "graham33.cachix.org-1:DqH72VpwSrACa3+L9eqh4bixjWx9IQUaxQtRh4gtkX8=" ];
  };

  system.stateVersion = "26.11";
}
