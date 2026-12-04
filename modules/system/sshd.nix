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
    "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAW2Sy4hy1YIo+BeaGsErFanSJcZNUVa1yU3wci0zdd8kr+PKLg1pUe+5D6SxCnEk7BrQwatiOqyltYY/o5TriSF16eB2ihwJWqExp8Lv8e1+F769vu+48FlDD9dTiBOGeG8bNpfJOl39wDdO+pn7aNeC8e1VvxynMb1HkZLAHglKivTRIql1K6kCmhQbqiVMeH1lIa7RGWb36qz6AhyK2LbOFPJ99w2sPW21BvRm3eQ18kPEqtf4aQnpPcXV8SaQuz0F7wMrzZXxqd/J7I+OiXyN/IgrTJ3yTSG0qcl9GgBEXbkc9LSTJH/vKEC1aBLz3l2y8U6YM4uyjGJOwH8Zgymi7yeC9U5Vbvmj+zVFgInJX7QlhA02jjpvz61KafmU8pd3RYbkcGSK2Cq+wJwpQXpxu4HWkC2y+SxeQHOPLGRM8Ew5gEm5t7sf19tRqEQh1GtoHhAxiWm40F8mhT92sWf0Q2I6iYMAlUzDGzdb4qzC0JePpGuY9pRwQpidLfTI0lyz+ddGJrltwi/eIoQXYTNAO92hUinSxBy3bFBrCRYWugBlRNJuDfAtlW+uYi5vVbGZ/NlYNPsgAL1QD8hOvSQjkrT3IG4MDEja3iCQUUnaM/D5Y+8QgIcqok4QL8zFO+roF5gbDJE7NYj41L12c5vlvIoKkQWc8D9v0T6knFVcmisPXf8cIDVV08AMNl+RofjPay/JKE0aQfhAvGn/SOfhCQQKxLgdraDvkFOHqHkhLVQfDmKxsHXAnmXntB1hmmydLoX0FXDSolsfU5dilu+900lMis/PBrV6pbmmrygvpZnCTVmb8oXSSaY+iSm324sjNNL3gzmIbPwiRxDQ5k+vK5/SjZrkkNHjLKTA08RyvXJa8AmJkm9WXMBN04WxP9TGtBg2ZDG8dgOk6UKEhFRuF980axdvl1xrfA4UdZXop4/xBPMu7h4Z00SRcWK3MZjLZGCWTOgRNP6WFKO0bBV1OqjIqMshodaDoXi79iCAuJq47o6ih0teaHZyCgsTwHjLbkIHIdG9KCGZ0b/dhW4HRJyVWH6swLhVUw8RNX/iEBsXx7KpxBAtb7r6R/eQpoY1+OghYnhrLdEIJOKWkwNpMD01pZIOpncPhBif3HTKLLen7cp/3eS3Yn3ICmGi+q03vWUe1sCwXuHTD45tDa4GiUteEnvqqZ26MOtHTBRpgICXYCkeY8AiHe1WUFD/CksDM4VgwCVt+iqf72mlW9CM9kxd/nlpie2miwzI9fdeqOLyD7t7EAK5Afb7wGzL6KDb3VafKKShb2puaH/a+aTsjBRkdQsBw2oJ2lvrGZvpH4beMSJpXl9VBpOV9HtlmQLZEUyuOZNGItZEVfBpWm+z+kQy354HsqLo/VVfd3VgYXJ1G1GMelw5vVLf7qnkJfCrU4m/fmjxyG9MeHBmsGGOJOtH//SvhHOG5N7mtiESmNnldckmTbMUPUSuzJfmQVcLSx8WrAQQjRg6Qqh0/g2v6++TkZsFrUAyGjm5lB375OlAqGPyKwRnJ7ANT8gwE6US9uSUeXQe2CVutjDEgziTDdRwws5Y4MHB3DpkGx0gnQVNIjeoB7+qqXZMajZRYTczwHQRG28jfmBA93KmUDLVsgZt0fz8V+Va5vfBInTNFn166KaL4vu8zwZc9vwm13WNSNIniBM6hNiPoZE5qKDHv9RlxGGruEeE3BMn+HaSa8o5fm5SC0/N370v0UYAnqlxKWX2fz6oqNi8JoOTG7WSO6H4YBWitRd0Z6nEJKjOtv6UR+V3hKFoPyYC3s6yK schrodingerzy@manifold"
    "ssh-rsa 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 schrodingerzy@manifold"
  ];
}
