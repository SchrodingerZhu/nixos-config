# Disko layout for "spark" — Dell Pro Max with GB10. Same layout as manifold:
#   * Single NVMe: GPT -> [ ESP (1G, vfat) | ZFS (rest) ], single-disk pool "rpool".
#   * ZFS native encryption (aes-256-gcm). The installer supplies the passphrase
#     in /tmp/zfs.key at create time; after that the pool prompts at boot.
#   * compression=zstd, ashift=12, xattr=sa, acltype=posixacl, atime=off,
#     autotrim=on, dedup=blake3.
#   * Ephemeral root: rpool/local/root gets an @blank snapshot at create time;
#     initrd rolls back to it every boot (see modules/system/impermanence.nix).
#   * Persistent datasets that survive the wipe: /nix, /home, /persist (+ the ESP).
{
  disko.devices = {
    disk = {
      nvme0 = {
        type = "disk";
        # The only NVMe slot. Not a by-id path, so that the installer can be
        # tested on a virtual disk.
        device = "/dev/nvme0n1";
        content = {
          type = "gpt";
          partitions = {
            ESP = {
              name = "ESP-nvme0";
              size = "1G";
              type = "EF00";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                mountOptions = [ "umask=0077" ];
                extraArgs = [ "-n" "ESP-NVME0" ];
              };
            };
            zfs = {
              name = "zfs-nvme0";
              size = "100%";
              content = {
                type = "zfs";
                pool = "rpool";
              };
            };
          };
        };
      };
    };

    zpool = {
      rpool = {
        type = "zpool";
        # Single vdev -> the pool consists of just one disk. mode = "" keeps it
        # a plain top-level vdev (no mirror/raidz possible with one device).
        mode = "";

        options = {
          ashift = "12";
          autotrim = "on";
        };

        rootFsOptions = {
          compression = "zstd";
          acltype = "posixacl";
          xattr = "sa";
          atime = "off";
          mountpoint = "none";
          dedup = "blake3";
          "com.sun:auto-snapshot" = "false";
          encryption = "aes-256-gcm";
          keyformat = "passphrase";
          keylocation = "file:///tmp/zfs.key";
        };
        postCreateHook = "zfs set keylocation=prompt rpool";

        datasets = {
          # Ephemeral root: wiped to @blank on every boot.
          "local/root" = {
            type = "zfs_fs";
            mountpoint = "/";
            postCreateHook = "zfs snapshot rpool/local/root@blank";
          };

          # Persistent: nix store.
          "local/nix" = {
            type = "zfs_fs";
            mountpoint = "/nix";
          };

          # Persistent: user data.
          "safe/home" = {
            type = "zfs_fs";
            mountpoint = "/home";
          };

          # Persistent: everything that must survive the root wipe
          # (/etc/nixos + git repo, machine-id, ssh host keys, NM profiles,
          #  KeePassXC db, var/lib state, secrets, ...).
          "safe/persist" = {
            type = "zfs_fs";
            mountpoint = "/persist";
          };
        };
      };
    };
  };
}
