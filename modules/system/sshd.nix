# SSH between the cluster hosts. Sketch runs sshd (key-only, port 5678,
# post-quantum key exchange) and the honeypot on port 22.
{ ... }:
{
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
}
