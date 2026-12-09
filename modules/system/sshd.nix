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
{ lib, ... }:
let
  # Post-quantum key exchange: Streamlined NTRU Prime first (under its two
  # names), then the two ML-KEM methods.
  postQuantumKex = [
    "sntrup761x25519-sha512"
    "sntrup761x25519-sha512@openssh.com"
    "mlkem768x25519-sha256"
    "mlkem768nistp256-sha256"
  ];

  # Classical key exchange above 256 bits, for clients that have none of the
  # post-quantum methods. A quantum computer can break these. The 256-bit
  # curves (curve25519, P-256) and the 2048-bit group are not offered.
  classicalKex = [
    "ecdh-sha2-nistp521"
    "ecdh-sha2-nistp384"
    "diffie-hellman-group18-sha512"
    "diffie-hellman-group16-sha512"
  ];
in
{
  services.openssh = {
    enable = true;
    ports = [ 5678 ];
    openFirewall = true; # opens 5678/tcp in the nftables firewall

    settings = {
      KexAlgorithms = postQuantumKex ++ classicalKex;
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

  # The client decides which method both sides use: it takes the first one in
  # its own list that the server has. "^" puts the post-quantum methods at the
  # head of the client's list and keeps the other methods for servers elsewhere.
  programs.ssh.extraConfig = "KexAlgorithms ^${lib.concatStringsSep "," postQuantumKex}";

  # Cluster sshd listens on :5678 (:22 is Cowrie). Addresses resolve through
  # /etc/hosts (from /persist/secrets/hosts), so no IPs appear here.
  programs.ssh.hosts."presheaf workstation manifold spark groupoid" = {
    order = 100;
    Port = 5678;
  };

  # Host keys of the cluster, so the first connection between hosts needs no
  # confirmation. Add a host here before its first boot.
  programs.ssh.knownHosts =
    let
      portNames = map (host: "[${host}]:5678");
    in
    {
      presheaf = {
        hostNames = portNames [ "presheaf" "workstation" ];
        publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIG4o9BfOc7Tu5TCLX3x3RD25cNajeQ0b3BHXxY+v7iFv";
      };
      manifold = {
        hostNames = portNames [ "manifold" ];
        publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINQwXIg1eRjWUsKyXdlVAY810P3vMM3w5it8UuWfJtnq";
      };
      spark = {
        hostNames = portNames [ "spark" ];
        publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIG+DPapEBv7nKci1mx6TTdTiKNjxA0BlFJ62J37sobhE";
      };
      groupoid = {
        hostNames = portNames [ "groupoid" ];
        publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINfYPywY5zSs0qqiP4XWsyWnmG4WbzSqkbbkgfeBw5xS";
      };
    };

  # Authorized public keys for inbound login: the user key of each host that
  # logs in to the others.
  users.users.schrodingerzy.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII3MmPmNv0RjGULxJZCDhVYg0HIpJU0LVlSIzXsPyFVy" # presheaf
  ]
  ++ import ./manifold-user-keys.nix;
}
