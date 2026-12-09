{
  description = "manifold — ASUS ROG Flow Z13 (GZ302EA, Strix Halo) NixOS laptop (ZFS single-disk, ephemeral root, niri + DMS)";

  inputs = {
    # Track nixos-unstable throughout.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Native Tauri build; the upstream AppImage forces its GTK backend to X11.
    bilibili-streamer = {
      url = "github:SchrodingerZhu/bilibili-streamer/nix-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Sketch Linux: the distribution these machines are built on. It brings
    # home-manager, disko, impermanence, the CachyOS kernel, niri, DMS,
    # vicinae, comin and the Sketch Control Panel; its nixpkgs follows ours.
    sketch = {
      url = "github:SketchLinux/sketch/dev";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # AI coding agents (claude-code, codex, ...) tracked ahead of nixpkgs;
    # numtide rebuilds daily against its own nixpkgs-unstable pin. NOT following
    # nixpkgs -> keeps cache.numtide.com hits (following would rebuild from
    # source). Consumed via a small overlay in both hosts' default.nix.
    llm-agents.url = "github:numtide/llm-agents.nix";

    # Writing-quality checks for coding agents (server, workers, MCP), and the
    # WireGuard network between the cluster hosts.
    agentic-writing-mcp = {
      url = "github:SchrodingerZhu/agentic-writing-mcp";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # NVIDIA DGX Spark hardware support (NVIDIA kernel, driver, fan control).
    # Only its module is used; it builds against the host nixpkgs.
    dgx-spark = {
      url = "github:graham33/nixos-dgx-spark";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Zen Browser (community flake), Twilight channel.
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ self, nixpkgs, sketch, ... }:
    let
      # A machine: the Sketch system, our modules, and the flake inputs as the
      # module argument `inputs`.
      host =
        path:
        sketch.lib.mkSystem {
          specialArgs = { inherit inputs; };
          modules = [ path ];
        };
    in
    {
      nixosConfigurations = {
        # Presheaf (workstation, master branch primary): AMD 9950X, ZFS stripe.
        # Kept in the flake so cross-branch merges don't break eval on either host.
        presheaf = host ./hosts/workstation/default.nix;

        # Laptop (this branch's primary): ASUS ROG Flow Z13 (GZ302EA, Strix Halo).
        manifold = host ./hosts/laptop/default.nix;

        # Spark: Dell Pro Max with GB10 (NVIDIA DGX Spark platform), aarch64.
        spark = host ./hosts/spark/default.nix;

        # Groupoid: Microsoft Surface Pro 11 (Snapdragon X Elite), aarch64.
        groupoid = host ./hosts/surface/default.nix;

        # Installer image for spark (see hosts/spark/installer.nix).
        spark-installer = nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit inputs;
            target = self.nixosConfigurations.spark;
          };
          modules = [ ./hosts/spark/installer.nix ];
        };

        # Installer image for groupoid (see hosts/surface/installer.nix).
        groupoid-installer = nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit inputs;
            target = self.nixosConfigurations.groupoid;
          };
          modules = [ ./hosts/surface/installer.nix ];
        };
      };

      packages.aarch64-linux = {
        spark-installer = self.nixosConfigurations.spark-installer.config.system.build.isoImage;
        groupoid-installer = self.nixosConfigurations.groupoid-installer.config.system.build.image;
      };
    };
}
