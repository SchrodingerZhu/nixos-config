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

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Pure module flake (no nixpkgs input to follow).
    impermanence.url = "github:nix-community/impermanence";

    # CachyOS kernel overlay, RELEASE branch (binary-cache backed).
    # IMPORTANT: do NOT override its nixpkgs (README mandate) — leave as-is.
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";

    # niri compositor flake. NOT following nixpkgs -> keeps niri.cachix hits
    # (overriding nixpkgs would rebuild niri from source).
    # epireyn fork: actively maintained; sodiboo upstream is stale and still
    # references libdisplay-info_0_2, removed from nixpkgs (sodiboo/niri-flake#1851).
    niri.url = "github:epireyn/niri-flake";

    # DankMaterialShell — doc recommends following nixpkgs.
    dms = {
      url = "github:AvengeMedia/DankMaterialShell/stable";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Vicinae launcher; its overlay builds against the host nixpkgs for graphics compatibility.
    vicinae.url = "github:vicinaehq/vicinae";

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

    # Sketch Linux control panel: system sheets, backups, scheduler, power, and
    # permission-gated computer use over MCP for niri.
    sketch-control-panel = {
      url = "github:SketchLinux/sketch-control-panel";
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
    inputs@{ self, nixpkgs, ... }:
    {
      nixosConfigurations = {
        # Presheaf (workstation, master branch primary): AMD 9950X, ZFS stripe.
        # Kept in the flake so cross-branch merges don't break eval on either host.
        presheaf = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit inputs; };
          modules = [ ./hosts/workstation/default.nix ];
        };

        # Laptop (this branch's primary): ASUS ROG Flow Z13 (GZ302EA, Strix Halo).
        manifold = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit inputs; };
          modules = [ ./hosts/laptop/default.nix ];
        };

        # Spark: Dell Pro Max with GB10 (NVIDIA DGX Spark platform), aarch64.
        spark = nixpkgs.lib.nixosSystem {
          system = "aarch64-linux";
          specialArgs = { inherit inputs; };
          modules = [ ./hosts/spark/default.nix ];
        };

        # Groupoid: Microsoft Surface Pro 11 (Snapdragon X Elite), aarch64.
        groupoid = nixpkgs.lib.nixosSystem {
          system = "aarch64-linux";
          specialArgs = { inherit inputs; };
          modules = [ ./hosts/surface/default.nix ];
        };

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
