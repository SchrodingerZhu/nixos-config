# Unattended installer for the host `target`: the part that every installer
# image shares. The image carries the built system, so the installation needs
# no network. A host adds its hardware support and the image format in
# hosts/<host>/installer.nix.
#
# The secrets come from the ZFSKEY partition of the USB stick, as
# <host>-secrets.tar.gpg (made by installer/pack-secrets.sh). The passphrase
# of that file becomes the ZFS passphrase.
{ target, pkgs, lib, ... }:
let
  host = target.config.networking.hostName;
  disks = lib.concatMapStringsSep " " (disk: disk.device) (
    lib.attrValues target.config.disko.devices.disk
  );
  installer = pkgs.writeShellApplication {
    name = "${host}-install";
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
      work=/run/${host}-install
      bundle=${host}-secrets.tar.gpg

      [ "$(id -u)" = 0 ] || { echo "Run ${host}-install as root."; exit 1; }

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

      lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL ${disks}
      echo
      echo "This installs NixOS for ${host} and ERASES ${disks}."
      read -r -p 'Type "erase" to continue: ' answer
      [ "$answer" = erase ] || { echo "Stopped. Nothing was changed."; exit 1; }

      # One passphrase: it opens the secrets and becomes the ZFS passphrase.
      while true; do
        systemd-ask-password --timeout=0 "ZFS passphrase for ${host}:" | tr -d '\n' > "$work/zfs.key"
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
        cp "$work/zfs-key.cred" "$work/stick/zfs-key-${host}.cred"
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
  networking.hostName = "${host}-installer";
  networking.hostId = target.config.networking.hostId;

  # Same ZFS as the installed system. A host installer that imports the
  # kernel module of its host gets the package from there.
  boot.supportedFilesystems.zfs = true;
  boot.zfs.package = lib.mkDefault target.config.boot.zfs.package;
  security.tpm2.enable = true;

  environment.systemPackages = [ installer ];

  # Start the installer on the first console.
  programs.bash.loginShellInit = ''
    if [ "$(tty)" = /dev/tty1 ] && [ ! -e /run/${host}-install-started ]; then
      sudo touch /run/${host}-install-started
      sudo ${host}-install || echo "Run 'sudo ${host}-install' to try again."
    fi
  '';
}
