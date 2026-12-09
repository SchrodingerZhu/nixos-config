# Installer image for "groupoid": a disk image for a USB stick.
#
# The NixOS ISO starts with GRUB and gives the kernel no device tree, and this
# machine does not start without one. This image starts with systemd-boot and
# a unified kernel image that contains the device tree, with the kernel and
# the initrd modules of the installed system (hardware.nix).
#
# Build (on an aarch64 host):  nix build .#groupoid-installer
# Write it to a stick:         installer/write-stick.sh
{
  config,
  inputs,
  target,
  pkgs,
  lib,
  modulesPath,
  ...
}:
let
  efiArch = pkgs.stdenv.hostPlatform.efiArch;
  # The store of the image, built as for the NixOS ISO. The partition builder
  # cannot copy the store paths itself: it follows a store path that is a
  # symbolic link, and Nix then refuses the copy.
  store = pkgs.callPackage (modulesPath + "/../lib/make-squashfs.nix") {
    storeContents = [
      config.system.build.toplevel
      target.config.system.build.toplevel
    ];
    # zstd: the image is large and is built and read once.
    comp = "zstd -Xcompression-level 6";
  };
in
{
  imports = [
    ../../installer/module.nix
    (modulesPath + "/profiles/installation-device.nix")
    (modulesPath + "/image/repart.nix")
    ./hardware.nix
    inputs.sketch.nixosModules.kernel
  ];

  # Same kernel as the installed system, with the linux-sp11 patch queue.
  sketch.kernel = "snapdragon-x";

  nixpkgs.config.allowUnfree = true; # the firmware package of hardware.nix
  hardware.enableRedistributableFirmware = true;
  boot.loader.grub.enable = false;

  # The live system, as on the NixOS ISO: the root in memory, and the store
  # read-only from the stick with a layer in memory for changes.
  fileSystems = {
    "/" = {
      fsType = "tmpfs";
      options = [ "mode=0755" ];
    };
    "/nix/.ro-store" = {
      device = "/dev/disk/by-partlabel/installer-store";
      fsType = "squashfs";
      options = [
        "threads=multi"
        "x-systemd.device-timeout=5min"
      ];
      neededForBoot = true;
    };
    "/nix/.rw-store" = {
      fsType = "tmpfs";
      options = [ "mode=0755" ];
      neededForBoot = true;
    };
    "/nix/store".overlay = {
      lowerdir = [ "/nix/.ro-store" ];
      upperdir = "/nix/.rw-store/store";
      workdir = "/nix/.rw-store/work";
    };
  };
  boot.initrd.availableKernelModules = [ "overlay" ];

  # The store is on the stick, so the USB-C port must stay as the firmware set
  # it for the whole session: the DSPs do not start in the live system (see
  # hardware.nix).
  boot.blacklistedKernelModules = [ "qcom_q6v5_pas" ];

  # A root shell when stage 1 fails; this is the only way to read the log on
  # a machine without a serial console.
  boot.initrd.systemd.emergencyAccess = true;

  # Nix must know the store paths of the image before it can copy the system
  # to the disk.
  systemd.services.register-nix-paths = {
    description = "Register Nix Store Paths";
    unitConfig.DefaultDependencies = false;
    wantedBy = [ "sysinit.target" ];
    before = [
      "sysinit.target"
      "shutdown.target"
      "nix-daemon.socket"
      "nix-daemon.service"
    ];
    after = [ "local-fs.target" ];
    conflicts = [ "shutdown.target" ];
    restartIfChanged = false;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      ${lib.getExe' config.nix.package.out "nix-store"} --load-db < /nix/store/nix-path-registration
    '';
  };

  image.repart = {
    enable = true;
    name = "groupoid-installer";
    partitions = {
      "10-esp" = {
        contents = {
          "/EFI/BOOT/BOOT${lib.toUpper efiArch}.EFI".source =
            "${config.systemd.package}/lib/systemd/boot/efi/systemd-boot${efiArch}.efi";
          "/EFI/Linux/${config.system.boot.loader.ukiFile}".source =
            "${config.system.build.uki}/${config.system.boot.loader.ukiFile}";
        };
        repartConfig = {
          Type = "esp";
          Format = "vfat";
          SizeMinBytes = "512M";
        };
      };
      "20-store".repartConfig = {
        Type = "linux-generic";
        Label = "installer-store";
        CopyBlocks = "${store}";
      };
    };
  };

  system.stateVersion = target.config.system.stateVersion;
}
