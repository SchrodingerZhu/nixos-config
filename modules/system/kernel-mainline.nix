# Latest mainline kernel from nixpkgs + the CachyOS ZFS source, for hosts that
# the CachyOS kernel overlay does not build for (it has x86_64 only).
#
# The nixpkgs ZFS is marked broken on the latest kernel until OpenZFS makes a
# release for it. The CachyOS source supports that kernel earlier, and it is
# the source that kernel.nix uses on the x86_64 hosts.
{
  inputs,
  config,
  lib,
  pkgs,
  ...
}:
let
  cachyos = inputs.nix-cachyos-kernel;
in
{
  boot.kernelPackages = pkgs.linuxPackages_latest.extend (
    final: prev: {
      zfs_cachyos =
        (final.callPackage "${cachyos}/zfs-cachyos" {
          inherit (cachyos) inputs;
          variant = "linux-cachyos";
        }).overrideAttrs
          (old: {
            # ARM SIMD: see packages/zfs-arm64-simd.
            patches =
              (old.patches or [ ])
              ++ lib.optionals pkgs.stdenv.hostPlatform.isAarch64 (import ../../packages/zfs-arm64-simd);
          });
    }
  );

  boot.zfs.package = config.boot.kernelPackages.zfs_cachyos;
}
