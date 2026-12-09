# Accounts, shared by every host. Sketch creates them, gives each the Sketch
# home, and reads the password hashes from /persist/secrets/<name>.hash.
{ inputs, sketch, ... }:
{
  # Our home modules take the flake inputs.
  home-manager.extraSpecialArgs = { inherit inputs; };

  sketch.users = {
    schrodingerzy = sketch.lib.admin {
      uid = 1000; # the same on every host; a fresh install would give 1000 to guest
      # Inbound login: the user key of each host that logs in to the others.
      keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII3MmPmNv0RjGULxJZCDhVYg0HIpJU0LVlSIzXsPyFVy" # presheaf
      ]
      ++ import ./manifold-user-keys.nix;
      # KeePassXC is the Secret Service and feeds the SSH agent.
      keyring.enable = false;
      home = ../home/default.nix;
    };

    # Guests: no sudo, no SSH keys (except on the workstation, see its
    # default.nix), and a gnome-keyring of their own.
    guest = sketch.lib.guest {
      uid = 1001;
      description = "Guest";
    };
    visitor = sketch.lib.guest {
      uid = 1002;
      description = "Visitor";
    };
  };
}
