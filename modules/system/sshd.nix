# Inbound SSH (the REAL daemon). Shared by every host.
#
#   * sshd listens on :5678 ONLY, public-key auth ONLY (no passwords, no
#     keyboard-interactive, no root login).
#   * The well-known port :22 is handed to a Cowrie honeypot instead -- see
#     modules/system/cowrie.nix.
#
# Ephemeral-root note: /etc is wiped every boot, so the host keys are kept on
# the persistent pool (/persist/etc/ssh). sshd's pre-start generates them there
# on first boot and reuses them afterwards, giving clients a STABLE host
# identity across the rollback (no "REMOTE HOST IDENTIFICATION HAS CHANGED").
{ ... }:
{
  services.openssh = {
    enable = true;
    ports = [ 5678 ];
    openFirewall = true; # opens 5678/tcp in the nftables firewall

    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      AuthenticationMethods = "publickey"; # key-only, belt-and-braces
      PermitRootLogin = "no";
    };

    # Host keys on the persistent dataset so they survive the every-boot wipe.
    hostKeys = [
      {
        path = "/persist/etc/ssh/ssh_host_ed25519_key";
        type = "ed25519";
      }
    ];
  };

  # Host keys of the cluster, so the first connection between hosts needs no
  # confirmation. Add a host here before its first boot.
  programs.ssh.knownHosts =
    let
      names = host: addresses: map (address: "[${address}]:5678") ([ host ] ++ addresses);
    in
    {
      schrodingerzy = {
        hostNames = names "schrodingerzy" [ "workstation" "192.168.0.92" "10.77.0.1" ];
        publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIG4o9BfOc7Tu5TCLX3x3RD25cNajeQ0b3BHXxY+v7iFv";
      };
      manifold = {
        hostNames = names "manifold" [ "192.168.0.60" "10.77.0.2" ];
        publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINQwXIg1eRjWUsKyXdlVAY810P3vMM3w5it8UuWfJtnq";
      };
      spark = {
        hostNames = names "spark" [ "192.168.0.58" "10.77.0.3" ];
        publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIG+DPapEBv7nKci1mx6TTdTiKNjxA0BlFJ62J37sobhE";
      };
      groupoid = {
        hostNames = names "groupoid" [ "192.168.0.4" "10.77.0.4" ];
        publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINfYPywY5zSs0qqiP4XWsyWnmG4WbzSqkbbkgfeBw5xS";
      };
    };

  # Authorized public keys for inbound login: the user key of each host that
  # logs in to the others.
  users.users.schrodingerzy.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII3MmPmNv0RjGULxJZCDhVYg0HIpJU0LVlSIzXsPyFVy" # workstation
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDF4+9qadJwjUNrlSRwF9mJeXyTDzSaMRygWvRQZH6ge schrodingerzy@manifold"
  ];
}
