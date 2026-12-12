# Settings every host of this cluster shares on top of Sketch.
{ ... }:
{
  # Security key or password for login and sudo.
  sketch.u2f.enable = true;

  # Altype: help for the text you type, in the fcitx5 candidate window.
  sketch.altype.enable = true;

  # The ZFS passphrase from the ZFSKEY stick (TPM-sealed per host).
  sketch.storage.usbUnlock.enable = true;

  # Each host follows its own clone of this repository, /persist/etc/nixos,
  # and switches to its own configuration when master there gets a new
  # commit. A push to GitHub deploys nothing: a host changes only when its
  # clone is updated. Whoever can commit to that clone can deploy the host.
  services.comin = {
    enable = true;
    remotes = [
      {
        name = "local";
        url = "/persist/etc/nixos";
        branches.main.name = "master";
      }
    ];
  };
}
