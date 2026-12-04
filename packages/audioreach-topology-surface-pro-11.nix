# AudioReach topology for the Surface Pro 11. The sound driver loads it as
# firmware; without it no sound card appears. linux-firmware has the file
# from a later release than the one in nixpkgs.
{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  alsa-utils,
  m4,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "audioreach-topology-surface-pro-11";
  version = "1.0.6";

  src = fetchFromGitHub {
    owner = "linux-msm";
    repo = "audioreach-topology";
    tag = "v${finalAttrs.version}";
    hash = "sha256-hnbc89qgxq8Gcgvu8PMz6f1PiClc94rC96LGqKyxdPk=";
  };

  nativeBuildInputs = [
    alsa-utils
    m4
  ];

  # The two commands of the project's CMake rules for one topology. The CMake
  # target also makes a diagram, which needs more tools.
  buildPhase = ''
    runHook preBuild
    m4 -I . X1E80100-Microsoft-Surface-Pro-11.m4 > topology.conf
    alsatplg -c topology.conf -o X1E80100-Microsoft-Surface-Pro-11-tplg.bin
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm444 X1E80100-Microsoft-Surface-Pro-11-tplg.bin -t $out/lib/firmware/qcom/x1e80100
    runHook postInstall
  '';

  meta = {
    description = "AudioReach topology for the Microsoft Surface Pro 11";
    homepage = "https://github.com/linux-msm/audioreach-topology";
    license = lib.licenses.bsd3;
    platforms = lib.platforms.linux;
  };
})
