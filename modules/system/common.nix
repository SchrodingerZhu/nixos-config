# Settings every host of this cluster shares on top of Sketch.
{ ... }:
{
  # Security key or password for login and sudo.
  sketch.u2f.enable = true;

  # The ZFS passphrase from the ZFSKEY stick (TPM-sealed per host).
  sketch.storage.usbUnlock.enable = true;

  # Each host pulls this repository and switches to its own configuration.
  services.comin = {
    enable = true;
    remotes = [
      {
        name = "origin";
        url = "https://github.com/SchrodingerZhu/nixos-config.git";
        branches.main.name = "master";
      }
    ];
  };
}
