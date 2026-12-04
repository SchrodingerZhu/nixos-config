# Agentic writing cluster: central server on the workstation, CPU workers on
# every host, GPU workers on the laptop (ROCm) and on spark (CUDA). Nodes talk
# over a dedicated WireGuard network, separate from the Proton tunnels: its
# routes live in `main`, so rule 150 in vpn.nix keeps them off the VPN.
#
# Secrets (outside this repo, 0400), in /persist/secrets/agentic-writing/:
#   wg.key         WireGuard private key of this host
#   cluster.token  shared token for workers and gateways
#   ASD-STE100_ISSUE9.pdf  (workstation) the licensed STE specification
#   hf.token       (GPU hosts) Hugging Face token for model downloads
{ inputs, config, lib, ... }:
let
  secrets = "/persist/secrets/agentic-writing";
  port = 51871;

  # Keyed by networking.hostName. `name` is the node name in the cluster.
  nodes = {
    schrodingerzy = {
      name = "workstation";
      address = "10.77.0.1";
      lanAddress = "192.168.0.92";
      publicKey = "B2e32VsPJbxFycEKpai9WAxImJYtVI6qrZGc+cfCUmc=";
    };
    manifold = {
      name = "manifold";
      address = "10.77.0.2";
      lanAddress = "192.168.0.60";
      publicKey = "3+/Px36Y4tmyB0IDp9JkTbILQ/PXFADosJgRNM2M0gk=";
      # The iGPU can map ~65 GiB (TTM limit); leave headroom for the desktop.
      gpu = {
        backend = "rocm";
        memoryBudget = "56GiB";
      };
    };
    spark = {
      name = "spark";
      address = "10.77.0.3";
      lanAddress = "192.168.0.58";
      publicKey = "NbU7Nicu8KnDcovLZQj22LQqgP9NgAq0vtBKrMQPdSc=";
      # Unified memory (128 GB); leave headroom for the system.
      gpu = {
        backend = "cuda";
        memoryBudget = "96GiB";
      };
    };
    groupoid = {
      name = "groupoid";
      address = "10.77.0.4";
      lanAddress = "192.168.0.4";
      publicKey = "czqsIHcuVNo5fbZb6igfyguTRnLyLNlG3chHrXaD9n8=";
    };
  };
  server = nodes.schrodingerzy;
  self = nodes.${config.networking.hostName};
  isServer = self == server;
  serverAddress = "${server.address}:7400";
in
{
  imports = [ inputs.agentic-writing-mcp.nixosModules.default ];

  services.agentic-writing = {
    clusterTokenFile = "${secrets}/cluster.token";
    adminUsers = [ "schrodingerzy" ];

    wireguard = {
      enable = true;
      address = "${self.address}/24";
      privateKeyFile = "${secrets}/wg.key";
      peers = map
        (node: {
          inherit (node) name publicKey;
          endpoint = "${node.lanAddress}:${toString port}";
          allowedIPs = [ "${node.address}/32" ];
        })
        (lib.filter (node: node != self) (lib.attrValues nodes));
    };

    server = lib.mkIf isServer {
      enable = true;
      listen = serverAddress;
      steSpecFile = "${secrets}/ASD-STE100_ISSUE9.pdf";
    };

    gateway = lib.mkIf (!isServer) {
      enable = true;
      inherit serverAddress;
    };

    worker.cpu = {
      enable = true;
      inherit serverAddress;
      nodeName = self.name;
    };

    worker.gpu = lib.mkIf (self ? gpu) (
      {
        enable = true;
        inherit serverAddress;
        nodeName = self.name;
        hfTokenFile = "${secrets}/hf.token";
      }
      // (self.gpu or { })
    );

    mcp.users = [ "schrodingerzy" "guest" ];
  };

  # Job store and pause state; models, artifacts and the result cache (the
  # cache carries a CACHEDIR.TAG, so restic skips it).
  environment.persistence."/persist".directories =
    map
      (directory: {
        inherit directory;
        user = "agentic-writing";
        group = "agentic-writing";
        mode = "0750";
      })
      [
        "/var/lib/agentic-writing"
        "/var/cache/agentic-writing"
      ];
}
