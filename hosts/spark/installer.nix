# Unattended installer image for "spark". It carries the built system, so the
# installation needs no network.
#
# Build (on an aarch64 host):  nix build .#spark-installer
# The secrets come from the ZFSKEY partition of the USB stick, as
# spark-secrets.tar.gpg (made by hosts/spark/pack-secrets.sh). The passphrase
# of that file becomes the ZFS passphrase.
{ inputs, target, pkgs, lib, modulesPath, ... }:
let
  installer = pkgs.writeShellApplication {
    name = "spark-install";
    runtimeInputs = with pkgs; [
      coreutils
      util-linux
      gnupg
      gnutar
      git
      systemd
      nixos-install-tools
      target.config.boot.zfs.package
    ];
    text = ''
      toplevel=${target.config.system.build.toplevel}
      disko=${target.config.system.build.diskoScript}
      work=/run/spark-install
      bundle=spark-secrets.tar.gpg

      [ "$(id -u)" = 0 ] || { echo "Run spark-install as root."; exit 1; }

      key_device=/dev/disk/by-label/ZFSKEY
      for _ in $(seq 60); do
        [ -e "$key_device" ] && break
        sleep 0.5
      done
      [ -e "$key_device" ] || { echo "No ZFSKEY partition found. Insert the USB stick."; exit 1; }

      mkdir -p "$work"
      mountpoint -q "$work" || mount -t tmpfs -o mode=0700 tmpfs "$work"
      mkdir -p "$work/stick"
      # When the image is written directly to the stick, the live system runs
      # from the whole device and a partition of it cannot be mounted
      # directly; a loop device over the partition can.
      mount_stick() {
        mount -t vfat "$@" "$key_device" "$work/stick" 2>/dev/null \
          || mount -t vfat -o loop "$@" "$key_device" "$work/stick"
      }
      mount_stick -o ro
      cp "$work/stick/$bundle" "$work/$bundle"
      umount "$work/stick"

      lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL /dev/nvme0n1
      echo
      echo "This installs NixOS for spark and ERASES /dev/nvme0n1."
      read -r -p 'Type "erase" to continue: ' answer
      [ "$answer" = erase ] || { echo "Stopped. Nothing was changed."; exit 1; }

      # One passphrase: it opens the secrets and becomes the ZFS passphrase.
      while true; do
        systemd-ask-password --timeout=0 "ZFS passphrase for spark:" | tr -d '\n' > "$work/zfs.key"
        if gpg --batch --quiet --pinentry-mode loopback --passphrase-file "$work/zfs.key" \
          --output "$work/secrets.tar" --decrypt "$work/$bundle"; then
          break
        fi
        echo "That passphrase does not open the secrets. Try again."
        rm -f "$work/secrets.tar"
      done

      ln -sf "$work/zfs.key" /tmp/zfs.key
      "$disko"

      # The archive holds persist/ and home/ with their owners and modes.
      tar --extract --preserve-permissions --numeric-owner --file "$work/secrets.tar" --directory /mnt
      if [ -e /mnt/persist/etc/nixos.bundle ]; then
        git clone --quiet /mnt/persist/etc/nixos.bundle /mnt/persist/etc/nixos
        git -C /mnt/persist/etc/nixos remote set-url origin "$(cat /mnt/persist/etc/nixos.origin)"
        chown -R 1000:100 /mnt/persist/etc/nixos
        rm /mnt/persist/etc/nixos.bundle /mnt/persist/etc/nixos.origin
      fi
      systemd-machine-id-setup --root=/mnt/persist

      nixos-install --root /mnt --system "$toplevel" --no-root-passwd --no-channel-copy

      # Seal the passphrase to this TPM for the USB unlock at boot.
      if systemd-creds encrypt --with-key=tpm2 --name=zfs-key "$work/zfs.key" "$work/zfs-key.cred"; then
        mount_stick
        cp "$work/zfs-key.cred" "$work/stick/zfs-key-${target.config.networking.hostName}.cred"
        umount "$work/stick"
      else
        echo "The TPM did not seal the passphrase. The system will ask for it at boot."
      fi

      rm -f /tmp/zfs.key
      umount "$work"
      umount -R /mnt
      zpool export rpool
      echo
      echo "Installation complete. Run 'reboot' and start the system from the internal disk."
    '';
  };
in
{
  imports = [
    (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix")
    inputs.dgx-spark.nixosModules.dgx-spark
  ];

  nixpkgs.hostPlatform = "aarch64-linux";
  networking.hostName = "spark-installer";
  networking.hostId = target.config.networking.hostId;

  # Same kernel, driver and ZFS as the installed system.
  hardware.dgx-spark.enable = true;
  services.dgx-dashboard.enable = lib.mkForce false;
  boot.supportedFilesystems.zfs = true;
  boot.zfs.package = target.config.boot.zfs.package;
  # The installer profile asks for every storage driver; the NVIDIA kernel
  # does not have all of them. List what this machine needs to boot from USB.
  hardware.enableAllHardware = lib.mkForce false;
  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "xhci_plat_hcd"
    "uas"
    "usb_storage"
    "usbhid"
    "hid_generic"
    "sd_mod"
    "nvme"
  ];
  security.tpm2.enable = true;

  isoImage.storeContents = [ target.config.system.build.toplevel ];
  # zstd: the image is large and is built and read once.
  isoImage.squashfsCompression = "zstd -Xcompression-level 6";
  image.baseName = lib.mkForce "spark-installer";

  environment.systemPackages = [ installer ];

  # Start the installer on the first console.
  programs.bash.loginShellInit = ''
    if [ "$(tty)" = /dev/tty1 ] && [ ! -e /run/spark-install-started ]; then
      sudo touch /run/spark-install-started
      sudo spark-install || echo "Run 'sudo spark-install' to try again."
    fi
  '';
}
