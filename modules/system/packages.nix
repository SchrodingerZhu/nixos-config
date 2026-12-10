# CLI/TUI tools for every account (the guests too), on top of the Sketch set.
# GUI applications are per user, in modules/home/packages.nix.
{ inputs, pkgs, lib, ... }:
{
  nixpkgs.overlays = [
    # claude-code / claude-desktop / codex / chatgpt from numtide/llm-agents.nix (cached).
    # Taken from its packages output, not overlays.shared-nixpkgs, so the
    # binaries match what numtide's CI pushed to cache.numtide.com.
    (final: prev: {
      inherit (inputs.llm-agents.packages.${prev.stdenv.hostPlatform.system})
        claude-code
        claude-desktop
        codex
        chatgpt
        ;
    })
    (final: prev: {
      # Prefer nixpkgs once it catches up with the local package.
      google-colab-cli =
        let
          local = final.callPackage ../../packages/google-colab-cli.nix { };
        in
        if prev ? google-colab-cli && lib.versionAtLeast prev.google-colab-cli.version local.version then
          prev.google-colab-cli
        else
          local;

      # Antigravity has a new release every few days. The local package files
      # are the nixpkgs ones, set to the latest upstream version; nixpkgs takes
      # over again when its version is the same or newer.
      antigravity-cli =
        let
          local = final.callPackage ../../packages/antigravity-cli/package.nix { };
        in
        if lib.versionAtLeast prev.antigravity-cli.version local.version then prev.antigravity-cli else local;
      antigravity-hub =
        let
          local = final.callPackage ../../packages/antigravity-hub/package.nix { };
        in
        if lib.versionAtLeast prev.antigravity-hub.version local.version then prev.antigravity-hub else local;

      # pi 1.9.0 adds the Google AI Ultra sign-in. llm-agents.nix takes over
      # again when its version is the same or newer.
      pi =
        let
          upstream = inputs.llm-agents.packages.${prev.stdenv.hostPlatform.system}.pi;
          local = final.callPackage ../../packages/pi/package.nix { pi = upstream; };
        in
        if lib.versionAtLeast upstream.version local.version then upstream else local;

      # ML-DSA 44 + Ed25519 keys for the SSH agent: upstream pull request 13522
      # at commit 4948f512, planned for 2.8.1. Remove this override when nixpkgs
      # has a release with the change; the patch then fails to apply.
      # OpenSSH in the check inputs makes the SSH agent tests run, which check
      # the generated keys against ssh-keygen.
      keepassxc = prev.keepassxc.overrideAttrs (old: {
        patches = old.patches ++ [ ../../packages/keepassxc-mldsa44-ed25519.patch ];
        nativeCheckInputs = (old.nativeCheckInputs or [ ]) ++ [ final.openssh ];
      });
    })
  ];

  sketch.packages = with pkgs; [
    python3
    claude-code
    codex
    pi
    antigravity-cli
    google-colab-cli
    gh # GitHub CLI
    nvtopPackages.amd # AMD Radeon 8060S (RDNA 3.5) iGPU

    # Dev tools (direnv itself comes from the Sketch home)
    texliveFull # full TeX Live (all packages) -- several GB
    sox # audio conversion / recording CLI (sox, play, rec)
    cloudflared # Cloudflare Tunnel client: `cloudflared access ssh`
  ];
}
