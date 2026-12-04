# Sound for "groupoid". The packages in nixpkgs do not have the two files that
# the Surface Pro 11 needs yet:
#   * the AudioReach topology, which the kernel loads as firmware;
#   * the ALSA UCM profile, which PipeWire reads.
# Remove this file when linux-firmware and alsa-ucm-conf in nixpkgs have them.
{ pkgs, ... }:
let
  topology = pkgs.callPackage ../../packages/audioreach-topology-surface-pro-11.nix { };

  # The profile is in the upstream repository after release 1.2.16.1.
  ucm = pkgs.alsa-ucm-conf.overrideAttrs (old: {
    version = "${old.version}-unstable-2026-11-30";
    src = pkgs.fetchFromGitHub {
      owner = "alsa-project";
      repo = "alsa-ucm-conf";
      rev = "1743834fe214";
      hash = "sha256-iF0QHY+h9jdp5C9T+GKm/UTxmrPRPCV0444qNzRbihU=";
    };
  });
  ucmPath = "${ucm}/share/alsa/ucm2";
in
{
  hardware.firmware = [ topology ];

  # alsa-lib has the path of the nixpkgs profiles built in, and this variable
  # replaces it. An overlay on alsa-ucm-conf would rebuild every package that
  # uses alsa-lib.
  environment.variables.ALSA_CONFIG_UCM2 = ucmPath;
  systemd.user.services.pipewire.environment.ALSA_CONFIG_UCM2 = ucmPath;
  systemd.user.services.wireplumber.environment.ALSA_CONFIG_UCM2 = ucmPath;
}
