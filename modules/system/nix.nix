# The LAN binary cache (SeaweedFS S3 on the workstation). The other Nix
# settings come from Sketch.
{ lib, pkgs, ... }:
let
  # TLS trust is configured in sccache.nix (leaf SAN has DNS:workstation).
  # Explicit https:// in endpoint avoids Nix parsing "workstation:" as a URI scheme.
  nixCacheUrl = "s3://nix-cache?endpoint=https://workstation:9000&region=auto&compression=zstd";
  awsCreds = "/persist/secrets/sccache/aws-credentials";

  # Cache upload failures do not fail local builds.
  postBuildPush = pkgs.writeShellScript "nix-cache-push" ''
    export AWS_SHARED_CREDENTIALS_FILE=${awsCreds}
    ${pkgs.coreutils}/bin/timeout 120 \
      nix --extra-experimental-features 'nix-command flakes' \
        copy --to '${nixCacheUrl}' $OUT_PATHS 2>/dev/null || true
  '';
in
{
  # The LAN cache comes first, numtide (llm-agents) last; Sketch adds the
  # public caches in between.
  nix.settings = {
    substituters = lib.mkMerge [
      (lib.mkBefore [ "${nixCacheUrl}&priority=30" ])
      [ "https://cache.numtide.com" ] # claude-code, claude-desktop, codex (numtide/llm-agents.nix)
    ];
    trusted-public-keys = lib.mkMerge [
      (lib.mkBefore [ "rustfs-nix-1:vljOeYpwlqy6/6YgzAJANzN0DzXNCXbCYtOcWNNMxs8=" ]) # LAN SeaweedFS cache
      [ "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=" ]
    ];

    # Both hosts use the same key to sign local builds.
    secret-key-files = [ "/persist/secrets/nix-cache-key.pem" ];
    post-build-hook = postBuildPush;
  };

  # The Nix daemon needs the shared S3 credentials.
  systemd.services.nix-daemon.environment.AWS_SHARED_CREDENTIALS_FILE = awsCreds;

  # Root accesses the store directly and needs default AWS credentials.
  # Recreate the credentials link after each ephemeral-root reset.
  systemd.tmpfiles.rules = [
    "d /root/.aws 0700 root root -"
    "L+ /root/.aws/credentials - - - - ${awsCreds}"
  ];
}
